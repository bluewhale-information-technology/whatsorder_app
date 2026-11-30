import 'package:get_it/get_it.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:whats_order/core/localization/locale_cubit.dart';
import 'package:whats_order/features/auth/otp/presentation/bloc/otp_bloc.dart';
import 'package:whats_order/features/auth/sign_up/presentation/cubit/onboarding_cubit.dart';
import 'package:whats_order/features/orders/notification/presentation/bloc/notification_bloc.dart';
import 'package:whats_order/features/orders/notification/presentation/bloc/notification_permission_cubit.dart';
import 'package:whats_order/features/orders/presentation/bloc/vendor_bloc.dart';
import 'package:whats_order/core/cache/session_cleaner.dart';
import 'package:whats_order/features/settings/presentation/bloc/add_product_bloc.dart';
import 'package:whats_order/features/settings/presentation/bloc/branches_bloc.dart';
import 'package:whats_order/features/settings/presentation/bloc/delete_product_bloc.dart';
import 'package:whats_order/features/settings/presentation/bloc/products_bloc.dart';
import 'package:whats_order/features/settings/presentation/bloc/logout_bloc.dart';
import 'package:whats_order/features/settings/presentation/bloc/change_password_bloc.dart';
import 'package:whats_order/features/settings/presentation/bloc/change_phone_bloc.dart';
import 'package:whats_order/features/settings/presentation/bloc/sectors_bloc.dart';
import 'package:whats_order/features/settings/presentation/bloc/update_profile_bloc.dart';
import 'package:whats_order/features/wallet/presentation/bloc/transaction_bloc.dart';
import 'package:whats_order/features/wallet/presentation/bloc/wallet_bloc.dart';
import '../core/network/network_info.dart';
import '../features/auth/sign_in/presentation/bloc/sign_in_bloc.dart';
import '../features/auth/sign_up/presentation/bloc/sign_up_bloc.dart';
import '../features/orders/presentation/bloc/orders_bloc.dart';

/*
|--------------------------------------------------------------------------
| Dependency Injection Setup (GetIt Service Locator)
|--------------------------------------------------------------------------
|
| Registers every Bloc as a factory (new instance each time it's
| requested) and shared services as lazy singletons. Call init() once
| at app startup, before runApp().
|
|--------------------------------------------------------------------------
*/

final sl = GetIt.instance;

Future<void> init() async {
  // Blocs
  sl.registerFactory(() => SignInBloc(sl()));
  sl.registerFactory(() => SignUpBloc(sl()));
  sl.registerFactory(() => OnboardingCubit());

  sl.registerFactory(() => OrdersBloc(sl()));
  sl.registerFactory(() => VendorBloc(sl()));
  sl.registerFactory(() => OtpBloc(sl()));
  sl.registerFactory(() => WalletBloc(sl()));
  sl.registerFactory(() => TransactionBloc(sl()));
  sl.registerFactory(() => NotificationBloc(sl()));
  sl.registerFactory(() => NotificationPermissionCubit());
  sl.registerFactory(() => BranchesBloc(sl()));
  sl.registerFactory(() => AddProductBloc(sl()));
  sl.registerFactory(() => ProductsBloc(sl()));
  sl.registerFactory(() => DeleteProductBloc(sl()));
  sl.registerFactory(() => ChangePasswordBloc(sl()));
  sl.registerFactory(() => ChangePhoneBloc(sl()));
  sl.registerFactory(() => SectorsBloc(sl()));
  sl.registerFactory(() => UpdateProfileBloc(sl()));
  sl.registerFactory(() => LogoutBloc(sl(), const LocalSessionCleaner()));

  // Add every new feature's Bloc here, e.g.:
  // sl.registerFactory(() => WalletBloc(sl()));

  // Network info
  sl.registerLazySingleton(() => InternetConnectionChecker());
  sl.registerLazySingleton<NetworkInfo>(() => NetworkInfoImpl(sl()));
  // Locale (persisted via CacheHelper — one instance for the whole app)
  sl.registerLazySingleton(() => LocaleCubit());
  // SharedPreferences
  final sharedPreferences = await SharedPreferences.getInstance();
  sl.registerLazySingleton(() => sharedPreferences);
}
