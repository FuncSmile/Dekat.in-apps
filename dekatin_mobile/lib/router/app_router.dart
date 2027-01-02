import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dekatin_mobile/core/theme/app_theme.dart';
import 'package:dekatin_mobile/features/auth/forgot_password_screen.dart';
import 'package:dekatin_mobile/features/auth/login_screen.dart';
import 'package:dekatin_mobile/features/auth/onboarding_screen.dart';
import 'package:dekatin_mobile/features/auth/register_screen.dart';
import 'package:dekatin_mobile/features/auth/splash_screen.dart';
import 'package:dekatin_mobile/features/customer/customer_activity_screen.dart';
import 'package:dekatin_mobile/features/customer/customer_favorites_screen.dart';
import 'package:dekatin_mobile/features/customer/customer_home_screen.dart';
import 'package:dekatin_mobile/features/customer/customer_map_screen.dart';
import 'package:dekatin_mobile/features/customer/customer_profile_screen.dart';
import 'package:dekatin_mobile/features/customer/customer_shell.dart';
import 'package:dekatin_mobile/features/customer/notifications_screen.dart';
import 'package:dekatin_mobile/features/customer/vendor_detail_screen.dart';
import 'package:dekatin_mobile/features/customer/wait_request_screen.dart';
import 'package:dekatin_mobile/features/vendor/vendor_dashboard_screen.dart';
import 'package:dekatin_mobile/features/vendor/vendor_location_screen.dart';
import 'package:dekatin_mobile/features/vendor/vendor_onboarding_screen.dart';
import 'package:dekatin_mobile/features/vendor/vendor_profile_screen.dart';
import 'package:dekatin_mobile/features/vendor/vendor_requests_screen.dart';
import 'package:dekatin_mobile/features/vendor/vendor_schedule_screen.dart';
import 'package:dekatin_mobile/features/vendor/vendor_shell.dart';
import 'package:dekatin_mobile/providers/auth_provider.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

/// Keeps splash, onboarding, login, and register on their original theme so
/// the pre-login experience stays untouched.
final _preLoginTheme = AppTheme.light();

Widget _preLogin(Widget child) => Theme(data: _preLoginTheme, child: child);

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.onDispose(refreshNotifier.dispose);

  ref.listen<AuthState>(authProvider, (prev, next) {
    final shouldRefresh =
        prev?.status != next.status ||
        prev?.onboardingCompleted != next.onboardingCompleted ||
        prev?.activeMode != next.activeMode;
    if (shouldRefresh) {
      refreshNotifier.refresh();
    }
  });

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final loc = state.matchedLocation;

      if (auth.status == AuthStatus.unknown) {
        return loc == '/splash' ? null : '/splash';
      }

      final isAuthPage =
          loc == '/login' ||
          loc == '/register' ||
          loc == '/forgot-password' ||
          loc == '/onboarding';

      if (!auth.isAuthenticated) {
        if (!auth.onboardingCompleted) {
          return loc == '/onboarding' ? null : '/onboarding';
        }
        return (loc == '/login' ||
                loc == '/register' ||
                loc == '/forgot-password')
            ? null
            : '/login';
      }

      if (loc == '/splash' || isAuthPage) {
        return auth.activeMode == AppMode.vendor
            ? '/vendor/dashboard'
            : '/customer/home';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, _) => _preLogin(const SplashScreen()),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (_, _) => _preLogin(const OnboardingScreen()),
      ),
      GoRoute(
        path: '/login',
        builder: (_, _) => _preLogin(const LoginScreen()),
      ),
      GoRoute(
        path: '/register',
        builder: (_, _) => _preLogin(const RegisterScreen()),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (_, state) => _preLogin(
          ForgotPasswordScreen(initialIdentifier: state.extra as String?),
        ),
      ),
      GoRoute(
        path: '/vendor/onboarding',
        builder: (_, _) => const VendorOnboardingScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/vendor-detail/:id',
        builder: (_, state) =>
            VendorDetailScreen(vendorId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/wait-request/:vendorId',
        builder: (_, state) =>
            WaitRequestScreen(vendorId: state.pathParameters['vendorId']!),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => CustomerShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/customer/home',
                builder: (_, _) => const CustomerHomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/customer/map',
                builder: (_, _) => const CustomerMapScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/customer/favorites',
                builder: (_, _) => const CustomerFavoritesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/customer/activity',
                builder: (_, _) => const CustomerActivityScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/customer/profile',
                builder: (_, _) => const CustomerProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => VendorShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/vendor/dashboard',
                builder: (_, _) => const VendorDashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/vendor/location',
                builder: (_, _) => const VendorLocationScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/vendor/requests',
                builder: (_, _) => const VendorRequestsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/vendor/schedules',
                builder: (_, _) => const VendorScheduleScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/vendor/profile',
                builder: (_, _) => const VendorProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
