import 'package:app/core/auth/auth_controller.dart';
import 'package:app/core/network/api_service.dart';
import 'package:app/core/theme/app_theme.dart';
import 'package:app/core/window/window_constraints.dart';
import 'package:app/features/admin/admin_portal.dart';
import 'package:app/features/auth/login_screen.dart';
import 'package:app/features/public/chat_screen.dart';
import 'package:app/features/public/citizen_dashboard.dart';
import 'package:app/features/public/citizen_post_item_screen.dart';
import 'package:app/features/public/public_portal.dart';
import 'package:app/features/staff/staff_portal.dart';
import 'package:app/shared/widgets/portal_minimum_guard.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeWindowConstraints();
  final apiService = await ApiService.create();
  runApp(LostFoundApp(apiService: apiService));
}

class LostFoundApp extends StatelessWidget {
  const LostFoundApp({super.key, required this.apiService});

  final ApiService apiService;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiService>.value(value: apiService),
        ChangeNotifierProvider<AuthController>(
          create: (_) => AuthController(apiService),
        ),
      ],
      child: const _AppRouter(),
    );
  }
}

class _AppRouter extends StatefulWidget {
  const _AppRouter();

  @override
  State<_AppRouter> createState() => _AppRouterState();
}

class _AppRouterState extends State<_AppRouter> {
  GoRouter? _router;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _router ??= _buildRouter(context.read<AuthController>());
  }

  GoRouter _buildRouter(AuthController auth) {
    return GoRouter(
      initialLocation: '/public',
      refreshListenable: auth,
      redirect: (context, state) {
        final location = state.matchedLocation;
        final isAuthenticated = auth.isAuthenticated;
        final role = auth.role;

        // Citizen-facing routes don't require staff/admin auth
        const citizenRoutes = {'/public', '/citizen-dashboard', '/post-item'};
        if (citizenRoutes.contains(location) ||
            location.startsWith('/chat/')) {
          return null;
        }

        if (!isAuthenticated && location != '/login') {
          return '/login';
        }

        if (isAuthenticated && location == '/login') {
          return auth.homeRoute;
        }

        if (location == '/staff' && role != 'STAFF') {
          return '/login';
        }

        if (location == '/admin' && role != 'ADMIN' && role != 'SUPERVISOR') {
          return '/login';
        }

        return null;
      },
      routes: [
        GoRoute(
          path: '/login',
          builder: (context, state) =>
              const PortalMinimumGuard(child: LoginScreen()),
        ),
        GoRoute(
          path: '/staff',
          builder: (context, state) => const PortalMinimumGuard(
            portalName: 'Staff Portal',
            minSize: Size(715, 700),
            child: StaffPortal(),
          ),
        ),
        GoRoute(
          path: '/admin',
          builder: (context, state) => const PortalMinimumGuard(
            portalName: 'Admin Portal',
            minSize: Size(715, 700),
            child: AdminPortal(),
          ),
        ),
        GoRoute(
          path: '/public',
          builder: (context, state) =>
              const PortalMinimumGuard(child: PublicPortal()),
        ),
        GoRoute(
          path: '/citizen-dashboard',
          builder: (context, state) => const CitizenDashboard(),
        ),
        GoRoute(
          path: '/post-item',
          builder: (context, state) => const CitizenPostItemScreen(),
        ),
        GoRoute(
          path: '/chat/:caseId',
          builder: (context, state) {
            final caseId = int.tryParse(state.pathParameters['caseId'] ?? '') ?? 0;
            final extra = state.extra as Map<String, dynamic>?;
            return ChatScreen(
              caseId: caseId,
              caseTitle: extra?['title'] as String? ?? 'Chat',
              holderLocationText: extra?['holder_location_text'] as String?,
              isMyItem: extra?['is_my_item'] as bool? ?? false,
              initialCaseStatus: extra?['case_status'] as String?,
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Rwanda Lost & Found',
      theme: buildAppTheme(),
      routerConfig: _router!,
    );
  }
}
