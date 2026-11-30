import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:whats_order/core/utils/logger.dart';

/// Whether the system currently lets the app show notifications.
///
/// Only reads the status; it never shows the permission prompt.
Future<bool> readNotificationsEnabled() async {
  // On iOS permission_handler needs a Podfile macro when built with
  // CocoaPods, so ask Firebase Messaging, which has no such requirement.
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    final settings = await FirebaseMessaging.instance.getNotificationSettings();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  // Covers the POST_NOTIFICATIONS permission on Android 13+ and the app's
  // notification switch on older versions.
  return Permission.notification.status.isGranted;
}

/// State is `true` while the banner should show: notifications are known to
/// be disabled and the user has not closed it.
///
/// It starts as `false` so nothing is shown before the first check answers.
class NotificationPermissionCubit extends Cubit<bool> {
  NotificationPermissionCubit({
    Future<bool> Function()? readEnabled,
    Future<bool> Function()? openSettings,
  }) : _readEnabled = readEnabled ?? readNotificationsEnabled,
       _openSettings = openSettings ?? openAppSettings,
       super(false);

  final Future<bool> Function() _readEnabled;
  final Future<bool> Function() _openSettings;

  bool _checking = false;
  bool _outdated = false;
  bool _dismissed = false;

  /// Re-reads the system status. Calls made while a check is running are
  /// merged into one follow-up check, so the latest status always wins.
  Future<void> refresh() async {
    if (_checking) {
      _outdated = true;
      return;
    }
    _checking = true;
    try {
      do {
        _outdated = false;
        final enabled = await _readEnabled();
        if (isClosed) return;
        if (!_outdated) emit(!enabled && !_dismissed);
      } while (_outdated);
    } catch (e) {
      // Keep the last known state; the next resume checks again.
      logger.w('Notification permission check failed: $e');
    } finally {
      _checking = false;
    }
  }

  /// Closes the banner until [clearDismissal] is called or the app restarts.
  void dismiss() {
    _dismissed = true;
    emit(false);
  }

  /// Forgets that the banner was closed, so the next [refresh] can show it.
  void clearDismissal() => _dismissed = false;

  /// Opens the app's page in the device settings.
  Future<void> openSettings() async {
    try {
      if (!await _openSettings()) {
        logger.w('Could not open the app settings');
      }
    } catch (e) {
      logger.w('Could not open the app settings: $e');
    }
  }
}
