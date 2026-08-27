import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../session/app_session.dart';
import '../../features/auth/data/auth_service.dart';
import '../../features/auth/data/mpin_service.dart';
import '../../features/auth/presentation/confirm_mpin_screen.dart';
import '../../features/auth/presentation/create_mpin_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/mpin_login_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/menu/presentation/pages/cart_page.dart';
import '../../features/menu/presentation/pages/menu_page.dart';
import '../../features/menu/presentation/pages/menu_period_page.dart';
import '../../features/menu/data/models/menu_period.dart';
import '../../features/order/data/repositories/order_repository.dart';
import '../../features/order/presentation/pages/view_orders_page.dart';
import '../../features/order/presentation/pages/compile_bill_page.dart';
import '../../features/order/presentation/pages/split_bill_page.dart';
import '../../features/kitchen/presentation/pages/kitchen_page.dart';

class AppRouter {
  AppRouter({
    required AuthService authService,
    required MpinService mpinService,
    required AppSession appSession,
    required this.orderRepository,
  })  : _authService = authService,
        _mpinService = mpinService,
        _appSession = appSession {
    _authListenable = _RouterRefreshListenable(
      authStream: _authService.authStateChanges,
      appSession: _appSession,
    );
  }

  final AuthService _authService;
  final MpinService _mpinService;
  final AppSession _appSession;
  final OrderRepository orderRepository;
  late final _RouterRefreshListenable _authListenable;

  static const splash = '/';
  static const login = '/login';
  static const createMpin = '/create-mpin';
  static const confirmMpin = '/confirm-mpin';
  static const mpinLogin = '/mpin-login';
  static const home = '/home';
  static const menuPeriod = '/menu-period';
  static const menu = '/menu';
  static const cart = '/cart';
  static const orders = '/orders';
  static const compileBill = '/compile-bill';
  static const splitBill = '/split-bill';
  static const kitchen = '/kitchen';

  GoRouter get router => GoRouter(
        initialLocation: splash,
        refreshListenable: _authListenable,
        redirect: _redirect,
        routes: [
          GoRoute(
            path: splash,
            builder: (context, state) => const SplashScreen(),
          ),
          GoRoute(
            path: login,
            builder: (context, state) => const LoginScreen(),
          ),
          GoRoute(
            path: createMpin,
            builder: (context, state) => const CreateMpinScreen(),
          ),
          GoRoute(
            path: confirmMpin,
            builder: (context, state) => ConfirmMpinScreen(
              pendingMpin: state.extra as String?,
            ),
          ),
          GoRoute(
            path: mpinLogin,
            builder: (context, state) => const MpinLoginScreen(),
          ),
          GoRoute(
            path: home,
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: menuPeriod,
            builder: (context, state) => const MenuPeriodPage(),
          ),
          GoRoute(
            path: menu,
            builder: (context, state) {
              final period = state.extra;
              if (period is MenuPeriod) {
                return MenuPage(period: period);
              }
              return const MenuPeriodPage();
            },
          ),
          GoRoute(
            path: cart,
            builder: (context, state) => CartPage(
              orderRepository: orderRepository,
            ),
          ),
          GoRoute(
            path: orders,
            builder: (context, state) => const ViewOrdersPage(),
          ),
          GoRoute(
            path: compileBill,
            builder: (context, state) => const CompileBillPage(),
          ),
          GoRoute(
            path: splitBill,
            builder: (context, state) => const SplitBillPage(),
          ),
          GoRoute(
            path: kitchen,
            builder: (context, state) => const KitchenPage(),
          ),
        ],
      );

  Future<String?> _redirect(BuildContext context, GoRouterState state) async {
    final location = state.matchedLocation;

    if (location == splash) {
      return null;
    }

    final rememberedUserId = await _authService.savedUserId();
    final activeUserId = _authService.userId;
    final userId = activeUserId ?? rememberedUserId;
    final hasRememberedAccount = rememberedUserId != null;

    final isProtectedRoute = location == home ||
        location == menuPeriod ||
        location == menu ||
        location == cart ||
        location == orders ||
        location == compileBill ||
        location == splitBill ||
        location == kitchen;

    if (userId == null) {
      _appSession.lock();
      if (location == login) return null;
      return login;
    }

    final hasMpin = await _mpinService.hasMpin(userId);

    if (!hasMpin) {
      if (!_authService.isAuthenticated) {
        if (location == login) return null;
        return login;
      }
      if (location == createMpin || location == confirmMpin) {
        return null;
      }
      return createMpin;
    }

    if (!_authService.isAuthenticated && hasRememberedAccount) {
      if (location == mpinLogin || location == login) {
        return null;
      }
      if (location == home ||
          location == menuPeriod ||
          location == menu ||
          location == cart ||
          location == orders ||
          location == compileBill ||
          location == splitBill ||
          location == kitchen) {
        return mpinLogin;
      }
      return null;
    }

    if (!_authService.isAuthenticated) {
      _appSession.lock();
      if (location == login) return null;
      return login;
    }

    if (!_appSession.isMpinUnlocked) {
      if (location == mpinLogin ||
          location == login ||
          location == createMpin ||
          location == confirmMpin) {
        return null;
      }
      if (location == home ||
          location == menuPeriod ||
          location == menu ||
          location == cart ||
          location == orders ||
          location == compileBill ||
          location == splitBill ||
          location == kitchen) {
        return mpinLogin;
      }
    }

    if (_appSession.isMpinUnlocked && isProtectedRoute) {
      return null;
    }

    if (_appSession.isMpinUnlocked &&
        (location == mpinLogin || location == login)) {
      return home;
    }

    return null;
  }
}

class _RouterRefreshListenable extends ChangeNotifier {
  _RouterRefreshListenable({
    required Stream<AuthState> authStream,
    required AppSession appSession,
  }) : _appSession = appSession {
    _authSubscription = authStream.listen((_) => notifyListeners());
    _appSession.addListener(notifyListeners);
  }

  final AppSession _appSession;
  late final dynamic _authSubscription;

  @override
  void dispose() {
    _authSubscription.cancel();
    _appSession.removeListener(notifyListeners);
    super.dispose();
  }
}
