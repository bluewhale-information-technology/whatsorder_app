# What's Order

A Flutter mobile app for **vendors** (individual or company) to receive customer order requests, send offers, manage their store, and top up a wallet. The UI is bilingual (English / Arabic, with RTL support).

- **Package name:** `whats_order` — version `1.2.8+22`
- **Android application ID:** `com.bluewhale.whatsorder`
- **Backend:** REST API at `` (see [`end_points.dart`](lib/core/network/end_points.dart))

## Table of Contents

1. [Features](#features)
2. [Tech Stack](#tech-stack)
3. [Project Architecture](#project-architecture)
4. [State Management](#state-management)
5. [Networking & Data Layer](#networking--data-layer)
6. [Localization & Theming](#localization--theming)
7. [Installation & Setup](#installation--setup)
8. [Testing & Code Quality](#testing--code-quality)
9. [Build & Release](#build--release)
10. [Additional Information](#additional-information)

---

## Features

**Authentication & onboarding**
- Sign in with phone and password (remember-me keys are stored in cache).
- Sign up with a terms-agreement field; sign-up conflicts are handled.
- 3-step onboarding wizard (`OnboardingCubit`): user info → store location (Google Maps picker) → file uploads (ID images via `image_picker`), with a **person / company** account-type toggle and sector selection loaded from the API.
- Phone OTP send/verify (`pinput`) and a multi-step **forgot password** flow (phone → OTP → new password).
- Splash screen that routes to Home or Sign In depending on whether an access token is cached.
- Automatic sign-out and redirect to Sign In when the API returns `401` (except on the login endpoint).

**Orders**
- Orders home screen with a welcome card, date picker, search (`SearchDelegate`), order table/rows and summary card.
- Order details with map/location view.
- Multi-select orders and **export to PDF** (`pdf`, `path_provider`, `downloadsfolder`, `permission_handler`).
- Make an offer on an order.
- Account verification screen and an inactive-account banner, driven by the vendor's verification/activation status.

**Notifications & SMS messages**
- Firebase Cloud Messaging with a background handler; local unread counters for notifications and SMS (`NotificationCounter`).
- Notification list and SMS-message list, each with "mark as pressed" actions; SMS cards can open external links (`url_launcher`).
- Notification permission cubit and permission banner.

**Wallet**
- Wallet balance and transaction history.
- Payment checkout in an in-app `WebView` (`webview_flutter`), pending session IDs kept in secure storage (`flutter_secure_storage`), and a confirm-payment step to credit the wallet.

**Settings & store management**
- Profile and editable store profile (including profile image upload).
- Branches: list, add, update, delete.
- Products (vendor services): list with filters, statistics and pagination; add (with photos), update, delete.
- Sectors tab.
- Change password and change phone number.
- Language switch (English / Arabic) via dialog.
- Terms & conditions screen, help center link (WhatsApp / web via `url_launcher`), and logout with confirmation (clears session data only).

**Shell**
- Bottom navigation container (`MainShell`) with **Orders / Wallet / Settings** tabs.

---

## Tech Stack

| Area | Details |
|---|---|
| Framework | Flutter (developed with Flutter 3.50.0 stable) |
| Language | Dart SDK `>=3.8.0 <4.0.0` |
| State management | `flutter_bloc` (Bloc + Cubit), `equatable` |
| Architecture | Feature-first folders, BLoC, factory-based repository (`BaseRepository`), service locator DI |
| Networking | `dio`, `internet_connection_checker` |
| Functional error handling | `dartz` (`Either<Failure, BaseRepository>`) |
| DI | `get_it` |
| Serialization | `json_annotation` + `json_serializable` / `build_runner` |
| Local storage | `shared_preferences`, `flutter_secure_storage` |
| Firebase | `firebase_core`, `firebase_auth`, `firebase_messaging` |
| Maps & location | `google_maps_flutter`, `geolocator`, `geocoding` |
| Media / files | `image_picker`, `pdf`, `path_provider`, `downloadsfolder`, `permission_handler` |
| UI | `material_ui`, `cupertino_ui`, `cupertino_icons`, `flutter_svg`, `pinput`, `webview_flutter`, `url_launcher`, Cairo font |
| i18n | `flutter_localizations`, `intl`, custom translation map |
| Logging | `logger` |
| Dev tools | `flutter_lints`, `build_runner`, `json_serializable`, `flutter_launcher_icons`, `change_app_package_name` |

---

## Project Architecture

The app is organised **feature-first**. Each feature holds its own `data/` (request/response models) and `presentation/` (blocs, screens, widgets). Cross-cutting code lives in `core/`.

```
Widget/Screen ──event──▶ Bloc ──▶ BaseRepository('XResponse').getData(request)
      ▲                    │                       │
      └──────state─────────┘          DioHelper ──▶ API  (Either<Failure, Response>)
```

1. A screen dispatches an event to a Bloc (provided via `sl<...>()` in `AppRouter`).
2. The Bloc emits a loading state, then calls `BaseRepository('<ResponseType>').getData(request)`.
3. The response model (which implements `BaseRepository`) performs the HTTP call through `DioHelper`, parses JSON, and returns `Either<Failure, BaseRepository>`.
4. The Bloc folds the result into a loaded or error state, mapping `Failure` types to messages.

### Folder structure

```
lib/
├── main.dart                     # Entry point, Firebase init, FCM background handler, MaterialApp
├── firebase_options.dart         # Generated FlutterFire options
├── base/
│   └── base_repository.dart      # Factory mapping a responseType string → response model
├── injection/
│   └── injection_container.dart  # GetIt registrations
├── core/
│   ├── cache/                    # CacheHelper (SharedPreferences), CacheKeys, SessionCleaner, ProfileName
│   ├── constants/                # app_assets.dart
│   ├── error/                    # exceptions.dart, failures.dart
│   ├── localization/             # AppLocalizations, AppTranslations (en/ar), LocaleCubit
│   ├── network/                  # DioHelper, EndPoints, NetworkInfo
│   ├── routing/                  # AppRouter (onGenerateRoute), NamedRoutes
│   ├── theme/                    # AppTheme, AppColors, AppTextStyles
│   ├── utils/                    # logger, navigation_helper, pdf_export, phone_utils,
│   │                             # price_formatter, payment_session_storage, account_type, constants
│   └── widgets/                  # Shared widgets (text fields, gradient button, map picker, ...)
└── features/
    ├── auth/
    │   ├── sign_in/              # data/ + presentation/{bloc,screens,widgets}
    │   ├── sign_up/              # data/ + presentation/{bloc,cubit,screens/steps,widgets}
    │   └── otp/                  # OTP + forgot-password flow
    ├── general_screens/          # splash_screen.dart
    ├── orders/
    │   ├── data/ + presentation/ # Orders, vendor, make-offer
    │   ├── notification/         # Notifications, counters, permission cubit/banner
    │   └── sms/                  # SMS messages
    ├── settings/
    │   ├── data/{branch,logout,password,phone,product,profile,sector}
    │   └── presentation/{bloc,screens,taps,utils,widgets}
    ├── shell/                    # MainShell (bottom navigation)
    └── wallet/                   # Wallet, transactions, payment WebView
test/                             # Widget and Bloc tests (+ helpers/harness.dart)
assets/{images,fonts,icons}/      # Images, Cairo font, icons
```

### Key files

| File | Responsibility |
|---|---|
| [`lib/main.dart`](lib/main.dart) | Initialises Firebase, FCM, `CacheHelper`, `DioHelper`, DI; builds `MaterialApp` under `BlocProvider<LocaleCubit>` |
| [`lib/base/base_repository.dart`](lib/base/base_repository.dart) | Single registry of all API response models |
| [`lib/injection/injection_container.dart`](lib/injection/injection_container.dart) | Service locator setup |
| [`lib/core/routing/app_router.dart`](lib/core/routing/app_router.dart) | Route generation and per-route `BlocProvider`s |
| [`lib/core/network/dio_helper.dart`](lib/core/network/dio_helper.dart) | Dio instance, headers, 401 interceptor |
| [`lib/core/network/end_points.dart`](lib/core/network/end_points.dart) | Base URL and all endpoint paths |

Startup order in `main()`: Firebase → FCM background handler and permission request → `CacheHelper.init()` → `NotificationCounter.loadFromCache()` → `DioHelper.init()` → `di.init()` → `runApp`.

---

## State Management

The app uses **`flutter_bloc`** with `equatable` for events and states.

- **Blocs** (event → state): `SignInBloc`, `SignUpBloc`, `OtpBloc`, `OrdersBloc`, `VendorBloc`, `WalletBloc`, `TransactionBloc`, `NotificationBloc`, `BranchesBloc`, `ProductsBloc`, `AddProductBloc`, `DeleteProductBloc`, `ChangePasswordBloc`, `ChangePhoneBloc`, `SectorsBloc`, `UpdateProfileBloc`, `LogoutBloc`.
- **Cubits:** `LocaleCubit` (app locale, `Cubit<Locale>`), `OnboardingCubit` (wizard step + accumulated form data in one state object), `NotificationPermissionCubit`.

Typical flow (sign in):

```
LoginEvent ─▶ LoadingSignInState ─▶ BaseRepository('SignInResponse').getData(request)
                                      ├─ Left(Failure)  ─▶ ErrorSignInState(message)
                                      └─ Right(response) ─▶ LoadedSignInState(response)
```

Examples of event sets: `OrdersBloc` handles `FetchOrdersEvent`, `ToggleOrderSelectionEvent`, `ViewOrderEvent`, `MakeOfferEvent`; `WalletBloc` handles `GetWalletEvent`, `StartCheckoutEvent`, `ConfirmPaymentEvent`; `BranchesBloc` handles fetch/add/update/delete events.

Blocs are provided to screens in `AppRouter` (`BlocProvider` / `MultiBlocProvider` with `sl<...>()`), so each route gets a fresh instance.

---

## Networking & Data Layer

### Dio configuration — `DioHelper`
- `BaseOptions(baseUrl: EndPoints.baseUrl, receiveDataWhenStatusError: true)`.
- Static helpers: `getData`, `postData`, `putData`, `deleteData`, `downloadMedia`.
- Headers set per request: `Accept: application/json`, `Content-Type: application/json` (omitted for multipart so Dio sets the boundary) and `Authorization: Bearer <accessToken>` read from cache (or an explicit `token`).
- Multipart uploads via `formDataOverride`; `isForm` converts a body map to `FormData`.
- **401 interceptor:** if the response is `401`, the request path is not the login endpoint, and a token exists, access/refresh tokens are removed and the app navigates to Sign In.

### Endpoints
All paths are defined in [`EndPoints`](lib/core/network/end_points.dart), grouped as Auth, Orders, Wallet/Payment, Notifications/SMS, Sectors, Profile, Branches and Products. No URL is hard-coded in repositories.

### Repository pattern — `BaseRepository`
`BaseRepository('<ResponseType>')` is a factory that returns the matching response model (e.g. `SignInResponse`, `OrdersResponse`, `WalletResponse`). Each response model:
- is annotated with `@JsonSerializable()` (generated `*.g.dart` files are committed),
- extends `Equatable` and implements `BaseRepository`,
- implements `getData(request)` which performs the call and returns `Either<Failure, BaseRepository>`.

Adding a response model requires registering it in `base_repository.dart`.

### Error handling
- `Failure` hierarchy (`core/error/failures.dart`): `ServerFailure`, `OfflineFailure`, `EmptyCacheFailure`.
- `ServerException` / `CacheException` exist in `core/error/exceptions.dart`.
- Response models catch `DioException` and extract `detail`, `message` or `title` from the body into a `ServerFailure`.
- Blocs map failures to messages; fallback messages live in `core/utils/constants.dart`.
- `NetworkInfo` / `NetworkInfoImpl` wrap `InternetConnectionChecker`.

### Local storage
- `CacheHelper` wraps `SharedPreferences`; every key is declared in `CacheKeys` (tokens, user model, language, phone, verification/activation status, etc.).
- `LocalSessionCleaner` clears only session data on logout (user model, verification status, tokens); language is kept.
- `PaymentSessionStorage` stores pending payment session and wallet IDs in `flutter_secure_storage`.

### Dependency injection — `GetIt`
In [`injection_container.dart`](lib/injection/injection_container.dart):
- All Blocs/Cubits (except `LocaleCubit`) are `registerFactory` (new instance per request).
- `InternetConnectionChecker`, `NetworkInfo`, `LocaleCubit` and `SharedPreferences` are `registerLazySingleton`.
- `LogoutBloc` receives a `LocalSessionCleaner`.
- Global accessor: `sl`.

---

## Localization & Theming

**Languages:** English (`en`, default) and Arabic (`ar`, RTL).

- Translations are a flat `Map<String, Map<String, String>>` in [`app_translations.dart`](lib/core/localization/app_translations.dart) — no ARB files or `gen-l10n` step.
- Use `context.tr('key')` in widgets; placeholders use `{name}` syntax, e.g. `context.tr('orders_count', {'count': '3'})`.
- `LocaleCubit` persists the language under `CacheKeys.appLang`; the same key is read for the `Accept-Language` header on downloads. The `MaterialApp` rebuilds on change, giving automatic RTL for Arabic.
- A test (`test/localization_audit_test.dart`) audits the translations.

**Theme:** a single Material 3 **light** theme (`AppTheme.lightTheme`) seeded from `AppColors.primaryGreen`, using the bundled **Cairo** font, rounded cards, a flat AppBar and a themed `NavigationBar`. **Dark mode is not implemented** (no dark theme or `ThemeMode` configuration).

---

## Installation & Setup

### Prerequisites
- Flutter SDK (stable; Dart `>=3.8.0 <4.0.0`)
- Android Studio / Android SDK with JDK 17 (the Kotlin `jvmTarget` is 17)
- A device or emulator with Google Play services (maps, FCM)

### Clone and install
```bash
git clone <repository-url>
cd whats_order
flutter pub get
```

### Configuration
| Item | Location | Notes |
|---|---|---|
| API base URL | [`lib/core/network/end_points.dart`](lib/core/network/end_points.dart) | `EndPoints.baseUrl` (no `.env` file is used) |
| Firebase (Android) | `android/app/google-services.json` | Project config tracked in the repo; `lib/firebase_options.dart` is generated by FlutterFire (`firebase.json`) |
| Google Maps key | `android/app/src/main/AndroidManifest.xml` (`com.google.android.geo.API_KEY`) | Replace with your own key for your environment |
| Release signing | `android/key.properties` + `upload-keystore.jks` | Git-ignored, see [Build & Release](#build--release) |

Android permissions declared: `INTERNET`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `POST_NOTIFICATIONS`.

### Generated code
`*.g.dart` files are committed. After changing a `@JsonSerializable` model, regenerate:
```bash
dart run build_runner build --delete-conflicting-outputs
```

### Run
```bash
flutter run
```

---

## Testing & Code Quality

```bash
flutter test            # run all tests in test/
flutter test test/branches_bloc_test.dart   # a single file
flutter analyze         # static analysis
dart format .           # formatting
```

Lints come from `package:flutter_lints/flutter.yaml` ([`analysis_options.yaml`](analysis_options.yaml)); `build/`, `android/` and `ios/` are excluded from analysis.

The test suite (`test/`) covers widget and Bloc tests for sign in, sign up conflicts, OTP / forgot password, home, products, add product, branches, profile and store profile, settings flows and dialogs, notifications and permission, SMS messages, splash, logout, phone utils and localization. Shared setup is in `test/helpers/harness.dart`.

---

## Build & Release

```bash
# Debug
flutter build apk --debug

# Release (signed with the release config)
flutter build apk --release
flutter build appbundle --release
```

**Release signing:** `android/app/build.gradle.kts` reads `android/key.properties` and expects:

```properties
keyAlias=...
keyPassword=...
storeFile=...        # path to the keystore (e.g. upload-keystore.jks)
storePassword=...
```

The `release` build type uses this signing config (minification/shrinking are not enabled). Without `key.properties`, release builds will fail at the signing step.

Version is taken from `pubspec.yaml` (`version: 1.2.8+22`). App icons are configured with `flutter_launcher_icons` (`assets/images/new_whats_icon.png`):
```bash
dart run flutter_launcher_icons
```

---

## Additional Information

- **Order of initialisation matters:** `CacheHelper` must be initialised before `DioHelper` and `LocaleCubit`, which both read from it.
- **FCM background handler** (`firebaseMessagingBackgroundHandler` in `main.dart`) increments the SMS counter when the message title contains `العميل اختارك`, otherwise the notification counter.
- **Navigation without context:** `navigatorKey` and `pushAndRemoveUntil` (`core/utils/navigation_helper.dart`) are used by the 401 interceptor.
- **Adding a feature:** create `data/` models implementing `BaseRepository`, register the model in `base_repository.dart`, add endpoints to `EndPoints`, register the Bloc in `injection_container.dart`, add a route in `NamedRoutes` / `AppRouter`, and add translations for both `en` and `ar`.
- **iOS:** the project contains an `ios/` folder and iOS entries in `firebase_options.dart`, but this README documents the Android workflow only.
- **Security note:** `android/app/google-services.json` and a Google Maps API key in `AndroidManifest.xml` are present in the repository. Restrict the key in Google Cloud Console and keep `key.properties` and keystores out of version control.
