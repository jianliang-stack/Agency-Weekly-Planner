import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'providers/session_provider.dart';
import 'providers/workspace_provider.dart';
import 'router/app_router.dart';
import 'services/calendar_conflict_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const AsmSuccessPlannerApp());
}

class AsmSuccessPlannerApp extends StatelessWidget {
  const AsmSuccessPlannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SessionProvider()),
        // Independent of session/workspace — Google sign-in state persists
        // across a manager's "TEAM VIEW" switches and is only relevant to
        // AdvisorDashboardScreen's Today's Schedule + Meeting Check-In.
        ChangeNotifierProvider(create: (_) => GoogleCalendarConnection()),
        // WorkspaceProvider re-binds to whichever uid SessionProvider currently
        // resolves to (the signed-in user, or the advisor a manager switched
        // into via "TEAM VIEW") — see WorkspaceProvider.bindUid().
        ChangeNotifierProxyProvider<SessionProvider, WorkspaceProvider>(
          create: (_) => WorkspaceProvider(),
          update: (context, session, workspace) {
            final ws = workspace ?? WorkspaceProvider();
            ws.bindUid(session.effectiveUid);
            return ws;
          },
        ),
      ],
      child: const _RouterHost(),
    );
  }
}

/// GoRouter is built exactly once and re-uses SessionProvider as its
/// `refreshListenable` — the router itself reacts to session changes, so we
/// must NOT rebuild the GoRouter instance on every SessionProvider update
/// (that would reset in-app navigation state on every login/role change).
class _RouterHost extends StatefulWidget {
  const _RouterHost();

  @override
  State<_RouterHost> createState() => _RouterHostState();
}

class _RouterHostState extends State<_RouterHost> {
  late final GoRouter _router = buildAppRouter(context.read<SessionProvider>());

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'ASM Success Planner',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: _router,
    );
  }
}
