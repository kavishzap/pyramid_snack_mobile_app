import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'core/router/app_router.dart';
import 'core/session/app_session.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/data/auth_service.dart';
import 'features/auth/data/mpin_service.dart';
import 'features/menu/data/repositories/menu_repository.dart';
import 'features/menu/data/models/menu_period.dart';
import 'features/menu/presentation/bloc/cart_cubit.dart';
import 'features/menu/presentation/bloc/menu_cubit.dart';
import 'features/company/data/company_service.dart';
import 'features/order/data/repositories/order_repository.dart';
import 'features/order/presentation/bloc/orders_cubit.dart';
import 'features/kitchen/presentation/bloc/kitchen_cubit.dart';

class LajoupaApp extends StatelessWidget {
  const LajoupaApp({
    super.key,
    required this.authService,
    required this.mpinService,
    required this.appSession,
    required this.appRouter,
    required this.menuRepository,
    required this.orderRepository,
    required this.cartCubit,
    required this.companyService,
  });

  final AuthService authService;
  final MpinService mpinService;
  final AppSession appSession;
  final AppRouter appRouter;
  final MenuRepository menuRepository;
  final OrderRepository orderRepository;
  final CartCubit cartCubit;
  final CompanyService companyService;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      authService: authService,
      mpinService: mpinService,
      appSession: appSession,
      companyService: companyService,
      child: MultiBlocProvider(
        providers: [
          BlocProvider<CartCubit>.value(value: cartCubit),
          BlocProvider<MenuCubit>(
            create: (_) => MenuCubit(repository: menuRepository),
          ),
          BlocProvider<OrdersCubit>(
            create: (_) => OrdersCubit(repository: orderRepository),
          ),
          BlocProvider<KitchenCubit>(
            create: (_) => KitchenCubit(repository: orderRepository),
          ),
        ],
        child: MaterialApp.router(
          title: 'Lokal POS',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          routerConfig: appRouter.router,
        ),
      ),
    );
  }
}

class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.authService,
    required this.mpinService,
    required this.appSession,
    required this.companyService,
    required super.child,
  });

  final AuthService authService;
  final MpinService mpinService;
  final AppSession appSession;
  final CompanyService companyService;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found in widget tree');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) {
    return authService != oldWidget.authService ||
        mpinService != oldWidget.mpinService ||
        appSession != oldWidget.appSession ||
        companyService != oldWidget.companyService;
  }
}

extension AppScopeExtension on BuildContext {
  AuthService get authService => AppScope.of(this).authService;
  MpinService get mpinService => AppScope.of(this).mpinService;
  AppSession get appSession => AppScope.of(this).appSession;
  CompanyService get companyService => AppScope.of(this).companyService;

  void goToHome() {
    appSession.unlock();
    GoRouter.of(this).go(AppRouter.home);
  }

  void goToLogin() => GoRouter.of(this).go(AppRouter.login);

  void goToCreateMpin() => GoRouter.of(this).go(AppRouter.createMpin);

  void goToConfirmMpin(String pendingMpin) =>
      GoRouter.of(this).push(AppRouter.confirmMpin, extra: pendingMpin);

  void goToMpinLogin() => GoRouter.of(this).go(AppRouter.mpinLogin);

  void goToMenuPeriod() => GoRouter.of(this).push(AppRouter.menuPeriod);

  void goToMenu([MenuPeriod? period]) {
    if (period == null) {
      GoRouter.of(this).push(AppRouter.menuPeriod);
      return;
    }
    GoRouter.of(this).push(AppRouter.menu, extra: period);
  }

  void goToCart() => GoRouter.of(this).push(AppRouter.cart);

  void goToOrders() => GoRouter.of(this).push(AppRouter.orders);

  void goToCompileBill() => GoRouter.of(this).push(AppRouter.compileBill);

  void goToSplitBill() => GoRouter.of(this).push(AppRouter.splitBill);

  void goToKitchen() => GoRouter.of(this).push(AppRouter.kitchen);
}
