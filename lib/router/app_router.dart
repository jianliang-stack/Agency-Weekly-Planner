import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/user_role.dart';
import '../providers/session_provider.dart';
import '../screens/admin_dashboard_screen.dart';
import '../screens/advisor_dashboard_screen.dart';
import '../screens/daily_planner_screen.dart';
import '../screens/home_shell.dart';
import '../screens/login_screen.dart';
import '../screens/monthly_dashboard_screen.dart';
import '../screens/not_provisioned_screen.dart';
import '../screens/project100_screen.dart';
import '../screens/registration_screen.dart';
import '../screens/weekly_matrix_screen.dart';

const _splashPath = '/splash';
const _loginPath = '/login';
const _registerPath = '/register';
const _pendingPath = '/pending';
const _adminPath = '/admin';
const _advisorHomePath = '/home';
const _defaultAuthedPath = '/project100';

/// The single global RBAC guard: every navigation (deep link, back button,
/// programmatic context.go()) is re-checked against SessionProvider.status
/// here, rather than each screen deciding for itself whether it's allowed to
/// render. This is the Flutter-Web equivalent of the original's
/// loginOverlay/applyPermissions() gate.
GoRouter buildAppRouter(SessionProvider session) {
  return GoRouter(
    initialLocation: _splashPath,
    refreshListenable: session,
    redirect: (context, state) {
      final status = session.status;
      final loc = state.matchedLocation;

      if (status == AuthStatus.initializing) {
        return loc == _splashPath ? null : _splashPath;
      }
      if (status == AuthStatus.unauthenticated) {
        return (loc == _loginPath || loc == _registerPath) ? null : _loginPath;
      }
      if (status == AuthStatus.unprovisioned) {
        return loc == _pendingPath ? null : _pendingPath;
      }
      // status == ready
      final isAdmin = session.role?.isAdmin ?? false;
      final isAdvisor = session.role?.isAdvisor ?? false;
      final defaultAuthedPath = isAdmin ? _adminPath : (isAdvisor ? _advisorHomePath : _defaultAuthedPath);
      if (loc == _adminPath && !isAdmin) {
        return defaultAuthedPath; // admin dashboard is admin-only, even via direct URL
      }
      final onGateway =
          loc == _splashPath || loc == _loginPath || loc == _registerPath || loc == _pendingPath || loc == '/';
      return onGateway ? defaultAuthedPath : null;
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const SizedBox.shrink()),
      GoRoute(
        path: _splashPath,
        builder: (context, state) => const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(path: _loginPath, builder: (context, state) => const LoginScreen()),
      GoRoute(path: _registerPath, builder: (context, state) => const RegistrationScreen()),
      GoRoute(path: _pendingPath, builder: (context, state) => const NotProvisionedScreen()),
      ShellRoute(
        builder: (context, state, child) => HomeShell(child: child),
        routes: [
          GoRoute(path: _advisorHomePath, builder: (context, state) => const AdvisorDashboardScreen()),
          GoRoute(path: '/project100', builder: (context, state) => const Project100Screen()),
          GoRoute(path: '/planner', builder: (context, state) => const DailyPlannerScreen()),
          GoRoute(path: '/matrix', builder: (context, state) => const WeeklyMatrixScreen()),
          GoRoute(path: '/dashboard', builder: (context, state) => const MonthlyDashboardScreen()),
          GoRoute(path: _adminPath, builder: (context, state) => const AdminDashboardScreen()),
        ],
      ),
    ],
  );
}
