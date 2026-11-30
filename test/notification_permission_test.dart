import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
// Firebase's own test mocks; the package comes with firebase_core.
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:whats_order/core/cache/session_cleaner.dart';
import 'package:whats_order/core/localization/app_localizations.dart';
import 'package:whats_order/core/localization/app_translations.dart';
import 'package:whats_order/features/orders/notification/presentation/bloc/notification_permission_cubit.dart';
import 'package:whats_order/features/orders/notification/presentation/widgets/notification_permission_banner.dart';
import 'package:whats_order/features/orders/presentation/bloc/orders_bloc.dart';
import 'package:whats_order/features/orders/presentation/bloc/vendor_bloc.dart';
import 'package:whats_order/features/settings/presentation/bloc/logout_bloc.dart';
import 'package:whats_order/features/shell/presentation/screens/main_shell.dart';
import 'package:whats_order/injection/injection_container.dart';

import 'helpers/harness.dart';

const _permissions = MethodChannel('flutter.baseflow.com/permissions/methods');
const _messaging = MethodChannel('plugins.flutter.io/firebase_messaging');

// Wire values of permission_handler.
const _notificationPermission = 17;
const _denied = 0;
const _granted = 1;
const _permanentlyDenied = 4;

String _en(String key) => kTranslations['en']![key]!;

Widget _app(Widget home, {String locale = 'en', ThemeData? theme}) {
  return MaterialApp(
    theme: theme,
    locale: Locale(locale),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  var androidStatus = _granted;
  var iosStatus = 1;

  setUp(() {
    calls = [];
    androidStatus = _granted;
    iosStatus = 1;
    messenger.setMockMethodCallHandler(_permissions, (call) async {
      calls.add(call);
      if (call.method == 'checkPermissionStatus') return androidStatus;
      if (call.method == 'openAppSettings') return true;
      return null;
    });
    messenger.setMockMethodCallHandler(_messaging, (call) async {
      calls.add(call);
      if (call.method == 'Messaging#getNotificationSettings') {
        return <String, int>{'authorizationStatus': iosStatus};
      }
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(_permissions, null);
    messenger.setMockMethodCallHandler(_messaging, null);
  });

  Iterable<String> methods() => calls.map((c) => c.method);

  group('NotificationPermissionCubit', () {
    test('shows nothing before the first check', () {
      expect(NotificationPermissionCubit().state, isFalse);
    });

    test('follows the system status in both directions', () async {
      var enabled = false;
      final cubit = NotificationPermissionCubit(
        readEnabled: () async => enabled,
      );
      final states = <bool>[];
      final sub = cubit.stream.listen(states.add);

      await cubit.refresh();
      await cubit.refresh();
      enabled = true;
      await cubit.refresh();
      await Future<void>.delayed(Duration.zero);

      // An unchanged status is not emitted twice.
      expect(states, [true, false]);
      await sub.cancel();
      await cubit.close();
    });

    test('merges overlapping checks and keeps the latest answer', () async {
      final answers = <Completer<bool>>[];
      final cubit = NotificationPermissionCubit(
        readEnabled: () {
          answers.add(Completer<bool>());
          return answers.last.future;
        },
      );
      final states = <bool>[];
      final sub = cubit.stream.listen(states.add);

      final first = cubit.refresh();
      cubit.refresh();
      cubit.refresh();
      expect(answers, hasLength(1));

      // Outdated by the later calls, so it is not shown.
      answers[0].complete(false);
      await Future<void>.delayed(Duration.zero);
      expect(answers, hasLength(2));
      answers[1].complete(true);
      await first;
      await Future<void>.delayed(Duration.zero);

      // Only the second answer (enabled) reached the UI.
      expect(states, [false]);
      expect(answers, hasLength(2));
      await sub.cancel();
      await cubit.close();
    });

    test(
      'a closed banner stays hidden until the dismissal is cleared',
      () async {
        final cubit = NotificationPermissionCubit(
          readEnabled: () async => false,
        );

        await cubit.refresh();
        cubit.dismiss();
        expect(cubit.state, isFalse);
        await cubit.refresh();
        expect(cubit.state, isFalse);

        cubit.clearDismissal();
        await cubit.refresh();
        expect(cubit.state, isTrue);
        await cubit.close();
      },
    );

    test('a check still running does not reopen a closed banner', () async {
      final answer = Completer<bool>();
      final cubit = NotificationPermissionCubit(
        readEnabled: () => answer.future,
      );

      final pending = cubit.refresh();
      cubit.dismiss();
      answer.complete(false);
      await pending;

      expect(cubit.state, isFalse);
      await cubit.close();
    });

    test('a failed check keeps the state and allows another one', () async {
      var fail = false;
      final cubit = NotificationPermissionCubit(
        readEnabled: () async => fail ? throw Exception('boom') : false,
      );

      await cubit.refresh();
      fail = true;
      await cubit.refresh();
      expect(cubit.state, isTrue);

      fail = false;
      await cubit.refresh();
      expect(cubit.state, isTrue);
      await cubit.close();
    });

    test('ignores an answer that arrives after close', () async {
      final answer = Completer<bool>();
      final cubit = NotificationPermissionCubit(
        readEnabled: () => answer.future,
      );

      final pending = cubit.refresh();
      await cubit.close();
      answer.complete(false);

      await expectLater(pending, completes);
    });

    test('a failure to open settings does not throw', () async {
      final cubit = NotificationPermissionCubit(
        openSettings: () async => throw Exception('boom'),
      );
      await expectLater(cubit.openSettings(), completes);
      await cubit.close();
    });
  });

  group('platform status', () {
    setUpAll(() async {
      setupFirebaseCoreMocks();
      await Firebase.initializeApp();
    });

    tearDown(() => debugDefaultTargetPlatformOverride = null);

    for (final entry in {
      _granted: true,
      _denied: false,
      _permanentlyDenied: false,
    }.entries) {
      test('Android status ${entry.key} -> enabled ${entry.value}', () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        androidStatus = entry.key;

        expect(await readNotificationsEnabled(), entry.value);
        expect(methods(), ['checkPermissionStatus']);
        expect(calls.single.arguments, _notificationPermission);
      });
    }

    // firebase_messaging wire values.
    for (final entry in {
      -1: false, // not determined
      0: false, // denied
      1: true, // authorized
      2: true, // provisional
    }.entries) {
      test('iOS status ${entry.key} -> enabled ${entry.value}', () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        iosStatus = entry.key;

        expect(await readNotificationsEnabled(), entry.value);
        expect(methods(), ['Messaging#getNotificationSettings']);
      });
    }
  });

  group('NotificationPermissionBanner', () {
    Future<NotificationPermissionCubit> pump(
      WidgetTester tester, {
      required bool enabled,
      String locale = 'en',
      ThemeData? theme,
      Future<bool> Function()? openSettings,
    }) async {
      final cubit = NotificationPermissionCubit(
        readEnabled: () async => enabled,
        openSettings: openSettings,
      );
      addTearDown(cubit.close);
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: BlocProvider.value(
              value: cubit,
              child: const Column(children: [NotificationPermissionBanner()]),
            ),
          ),
          locale: locale,
          theme: theme,
        ),
      );
      await cubit.refresh();
      await tester.pumpAndSettle();
      return cubit;
    }

    testWidgets('takes no space while notifications are enabled', (
      tester,
    ) async {
      await pump(tester, enabled: true);

      expect(find.byIcon(Icons.notifications_off_outlined), findsNothing);
      expect(
        tester.getSize(find.byType(NotificationPermissionBanner)).height,
        0,
      );
    });

    for (final locale in ['en', 'ar']) {
      testWidgets('shows icon, message and action ($locale)', (tester) async {
        await pump(tester, enabled: false, locale: locale);
        final table = kTranslations[locale]!;

        expect(find.byIcon(Icons.notifications_off_outlined), findsOneWidget);
        for (final key in [
          'notifications_disabled_title',
          'notifications_disabled_message',
          'enable_notifications',
        ]) {
          expect(find.text(table[key]!), findsOneWidget, reason: key);
        }
      });
    }

    testWidgets('tapping anywhere on it opens the settings once', (
      tester,
    ) async {
      var opened = 0;
      await pump(
        tester,
        enabled: false,
        openSettings: () async {
          opened++;
          return true;
        },
      );

      await tester.tap(find.text(_en('notifications_disabled_message')));
      await tester.pumpAndSettle();

      expect(opened, 1);
      // Still disabled, so it stays.
      expect(find.text(_en('enable_notifications')), findsOneWidget);
    });

    for (final locale in ['en', 'ar']) {
      testWidgets('the close button only hides the banner ($locale)', (
        tester,
      ) async {
        await pump(tester, enabled: false, locale: locale);
        final close = find.byIcon(Icons.close_rounded);
        // At the end of the card: right in English, left in Arabic.
        final cardCenter = tester
            .getCenter(find.byType(NotificationPermissionBanner))
            .dx;
        expect(
          tester.getCenter(close).dx,
          locale == 'en' ? greaterThan(cardCenter) : lessThan(cardCenter),
        );

        await tester.tap(close);
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.notifications_off_outlined), findsNothing);
        expect(methods(), isNot(contains('openAppSettings')));
      });
    }

    testWidgets('uses the real openAppSettings by default', (tester) async {
      await pump(tester, enabled: false);

      await tester.tap(find.text(_en('enable_notifications')));
      await tester.pumpAndSettle();

      expect(methods(), ['openAppSettings']);
    });

    testWidgets('colors follow the theme brightness', (tester) async {
      Future<Color?> background(Brightness brightness) async {
        await tester.pumpWidget(const SizedBox());
        await pump(
          tester,
          enabled: false,
          theme: ThemeData(brightness: brightness),
        );
        return tester
            .widget<Material>(
              find
                  .ancestor(
                    of: find.byIcon(Icons.notifications_off_outlined),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .color;
      }

      final light = await background(Brightness.light);
      final dark = await background(Brightness.dark);

      expect(light!.computeLuminance(), greaterThan(0.7));
      expect(dark!.computeLuminance(), lessThan(0.1));
    });

    for (final locale in ['en', 'ar']) {
      testWidgets('no overflow on a narrow screen with large text ($locale)', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(280, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);

        await pump(tester, enabled: false, locale: locale);

        expect(tester.takeException(), isNull);
      });
    }
  });

  group('MainShell', () {
    setUpAll(() async {
      setupFirebaseCoreMocks();
      await Firebase.initializeApp();
    });

    setUp(() async {
      await initPrefs();
      await sl.reset();
      sl.registerFactory<OrdersBloc>(() => RecordingOrdersBloc());
      sl.registerFactory<VendorBloc>(() => RecordingVendorBloc());
      sl.registerFactory(
        () => LogoutBloc(FakeNetwork(), const LocalSessionCleaner()),
      );
      sl.registerFactory(() => NotificationPermissionCubit());
    });

    tearDown(() => sl.reset());

    Future<void> resume(WidgetTester tester) async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
    }

    int checks() => methods().where((m) => m == 'checkPermissionStatus').length;

    testWidgets('banner follows the permission across resumes and tabs', (
      tester,
    ) async {
      useTallScreen(tester);
      androidStatus = _denied;
      await tester.pumpWidget(_app(const MainShell()));
      await tester.pumpAndSettle();

      final banner = find.text(_en('enable_notifications'));
      expect(banner, findsOneWidget);
      expect(checks(), 1);
      // Floats above the navigation bar without moving the tab.
      expect(
        tester.getBottomLeft(find.byType(NotificationPermissionBanner)).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.text(_en('nav_orders'))).dy),
      );
      expect(tester.getTopLeft(find.byType(AppBar)).dy, 0);

      await tester.tap(find.text(_en('nav_settings')));
      await tester.pumpAndSettle();
      expect(banner, findsOneWidget);
      expect(checks(), 1, reason: 'switching tabs must not re-check');

      await tester.tap(banner);
      await tester.pumpAndSettle();
      expect(methods(), contains('openAppSettings'));

      // Back from settings without enabling.
      await resume(tester);
      expect(banner, findsOneWidget);
      expect(checks(), 2);

      // Back from settings after enabling.
      androidStatus = _granted;
      await resume(tester);
      expect(banner, findsNothing);
      expect(checks(), 3);

      // Disabled again later.
      androidStatus = _permanentlyDenied;
      await resume(tester);
      expect(banner, findsOneWidget);

      expect(methods(), isNot(contains('requestPermissions')));
      expect(methods(), isNot(contains('Messaging#requestPermission')));
    });

    testWidgets('showing and hiding the banner keeps the tab state', (
      tester,
    ) async {
      useTallScreen(tester);
      await tester.pumpWidget(_app(const MainShell()));
      await tester.pumpAndSettle();
      final stack = tester.state(find.byType(Navigator));
      final home = tester.element(find.byType(AppBar));

      androidStatus = _denied;
      await resume(tester);
      androidStatus = _granted;
      await resume(tester);

      expect(tester.element(find.byType(AppBar)), same(home));
      expect(tester.state(find.byType(Navigator)), same(stack));
    });

    testWidgets('closed banner returns only after leaving the app', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(411, 890);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      androidStatus = _denied;
      await tester.pumpWidget(_app(const MainShell()));
      await tester.pumpAndSettle();
      final banner = find.text(_en('enable_notifications'));

      await tester.tap(find.text(_en('nav_settings')));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      final logout = find.text(_en('logout'));
      expect(logout.hitTestable(), findsNothing);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(banner, findsNothing);
      expect(logout.hitTestable(), findsOneWidget);

      await tester.tap(find.text(_en('nav_orders')));
      await tester.pumpAndSettle();
      expect(banner, findsNothing);

      // E.g. the notification shade: focus is lost, the app is not left.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(banner, findsNothing);

      await resume(tester);
      expect(banner, findsOneWidget);
    });

    testWidgets('closed banner returns when the shell is created again', (
      tester,
    ) async {
      useTallScreen(tester);
      androidStatus = _denied;
      await tester.pumpWidget(_app(const MainShell()));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      await tester.pumpWidget(_app(const SizedBox()));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(const MainShell()));
      await tester.pumpAndSettle();

      expect(find.text(_en('enable_notifications')), findsOneWidget);
    });

    testWidgets('stops checking once the shell is gone', (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(_app(const MainShell()));
      await tester.pumpAndSettle();

      await tester.pumpWidget(_app(const SizedBox()));
      await tester.pumpAndSettle();
      calls.clear();
      await resume(tester);

      expect(checks(), 0);
    });
  });
}
