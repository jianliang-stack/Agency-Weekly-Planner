// DEV-ONLY visual test harness — not shipped, not referenced by main.dart.
// Renders the 4 module screens against an in-memory fake Firebase (no real
// login/network needed) so layout bugs can be reproduced and fixed in a real
// browser. Run with:
//   flutter run -d web-server --web-port=8765 -t lib/dev_harness.dart
// Delete this file once layout verification is done.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/session_provider.dart';
import 'providers/workspace_provider.dart';
import 'repositories/dashboard_settings_repository.dart';
import 'repositories/follow_up_repository.dart';
import 'repositories/matrix_repository.dart';
import 'repositories/pending_approval_repository.dart';
import 'repositories/planner_repository.dart';
import 'repositories/policy_repository.dart';
import 'repositories/prospect_repository.dart';
import 'screens/daily_planner_screen.dart';
import 'screens/monthly_dashboard_screen.dart';
import 'screens/project100_screen.dart';
import 'screens/weekly_matrix_screen.dart';
import 'services/auth_service.dart';
import 'services/user_repository.dart';
import 'theme/app_theme.dart';
import 'utils/week_utils.dart';

const _demoUid = 'demo-uid';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final firestore = FakeFirebaseFirestore();
  await _seed(firestore);

  final auth = MockFirebaseAuth(
    signedIn: true,
    mockUser: MockUser(uid: _demoUid, email: 'demo@test.com', displayName: 'Demo Manager'),
  );

  runApp(_HarnessApp(firestore: firestore, auth: auth));
}

Future<void> _seed(FakeFirebaseFirestore firestore) async {
  final weekId = currentWeekId();
  final users = firestore.collection('users');

  await users.doc(_demoUid).set({
    'uid': _demoUid,
    'email': 'demo@test.com',
    'username': 'Demo Manager',
    'agencyId': 'ASM',
    'role': 'manager',
    'managerUid': null,
    'active': true,
    'createdAt': Timestamp.now(),
    'updatedAt': Timestamp.now(),
  });

  final prospects = users.doc(_demoUid).collection('prospects');
  const prospectSeed = [
    {'name': 'Ahmad Faiz', 'status': 'prospect', 'potential': 'High'},
    {'name': 'Siti Aisyah', 'status': 'customer', 'potential': 'Medium'},
    {'name': 'Chong Wei Ming', 'status': 'prospect', 'potential': 'Low'},
    {'name': 'Priya Devi', 'status': 'customer', 'potential': 'High'},
  ];
  for (final p in prospectSeed) {
    await prospects.add({
      'title': 'Mr.',
      'name': p['name'],
      'code': '+60',
      'tel': '123456789',
      'source': 'Referral',
      'age': '26-35',
      'marital': 'Single',
      'occ': 'Engineer',
      'income': 5000,
      'known': '1 - 3 Years',
      'close': 'A - Very Close',
      'potential': p['potential'],
      'status': p['status'],
      'createdAt': Timestamp.now(),
      'updatedAt': Timestamp.now(),
    });
  }

  await users.doc(_demoUid).collection('policies').add({
    'date': Timestamp.now(),
    'name': 'Ahmad Faiz',
    'plan': 'Term Life',
    'mode': 'Cash',
    'fyp': 1200.0,
    'ptpc': 100.0,
    'fyc': 600.0,
    'createdAt': Timestamp.now(),
    'updatedAt': Timestamp.now(),
  });

  await users.doc(_demoUid).collection('matrixWeeks').doc(weekId).set({
    'weekId': weekId,
    'entries': {
      'make_apt': {'Mon': 2, 'Tue': 1, 'Wed': 0, 'Thu': 1, 'Fri': 2, 'Sat': 0, 'Sun': 0},
      'apt': {'Mon': 1, 'Tue': 1, 'Wed': 0, 'Thu': 1, 'Fri': 1, 'Sat': 0, 'Sun': 0},
      'approach': {'Mon': 3, 'Tue': 2, 'Wed': 1, 'Thu': 2, 'Fri': 3, 'Sat': 0, 'Sun': 0},
      'pres': {'Mon': 1, 'Tue': 1, 'Wed': 0, 'Thu': 1, 'Fri': 1, 'Sat': 0, 'Sun': 0},
      'follow': {'Mon': 0, 'Tue': 0, 'Wed': 0, 'Thu': 0, 'Fri': 0, 'Sat': 0, 'Sun': 0},
      'close': {'Mon': 0, 'Tue': 1, 'Wed': 0, 'Thu': 0, 'Fri': 1, 'Sat': 0, 'Sun': 0},
      'ref': {'Mon': 0, 'Tue': 0, 'Wed': 0, 'Thu': 0, 'Fri': 0, 'Sat': 0, 'Sun': 0},
      'serv': {'Mon': 0, 'Tue': 0, 'Wed': 0, 'Thu': 0, 'Fri': 0, 'Sat': 0, 'Sun': 0},
      'reg_con': {'Mon': 0, 'Tue': 0, 'Wed': 0, 'Thu': 0, 'Fri': 0, 'Sat': 0, 'Sun': 0},
      'rec_app': {'Mon': 0, 'Tue': 0, 'Wed': 0, 'Thu': 0, 'Fri': 0, 'Sat': 0, 'Sun': 0},
    },
    'leaderNotes': 'Great progress this week.',
    'updatedAt': Timestamp.now(),
  });

  await users.doc(_demoUid).collection('settings').doc('dashboard').set({
    'targetFyc': 10000.0,
    'actualFycOverride': null,
    'recBYB': 2,
    'recTraining': 1,
    'updatedAt': Timestamp.now(),
  });
}

class _HarnessApp extends StatelessWidget {
  final FakeFirebaseFirestore firestore;
  final MockFirebaseAuth auth;
  const _HarnessApp({required this.firestore, required this.auth});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => SessionProvider(
            authService: AuthService(auth: auth),
            userRepository: UserRepository(firestore: firestore),
            pendingApprovalRepository: PendingApprovalRepository(firestore: firestore),
          ),
        ),
        ChangeNotifierProxyProvider<SessionProvider, WorkspaceProvider>(
          create: (_) => WorkspaceProvider(
            prospectRepo: ProspectRepository(firestore: firestore),
            policyRepo: PolicyRepository(firestore: firestore),
            followUpRepo: FollowUpRepository(firestore: firestore),
            plannerRepo: PlannerRepository(firestore: firestore),
            matrixRepo: MatrixRepository(firestore: firestore),
            settingsRepo: DashboardSettingsRepository(firestore: firestore),
          ),
          update: (context, session, workspace) {
            final ws = workspace!;
            ws.bindUid(session.effectiveUid);
            return ws;
          },
        ),
      ],
      child: MaterialApp(
        title: 'Dev Harness',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const _HarnessShell(),
      ),
    );
  }
}

class _HarnessShell extends StatefulWidget {
  const _HarnessShell();

  @override
  State<_HarnessShell> createState() => _HarnessShellState();
}

class _HarnessShellState extends State<_HarnessShell> {
  int _index = 0;
  static const _screens = [
    Project100Screen(),
    DailyPlannerScreen(),
    WeeklyMatrixScreen(),
    MonthlyDashboardScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>();
    if (session.profile == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      body: IndexedStack(index: _index, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.groups_outlined), label: 'Project 100'),
          NavigationDestination(icon: Icon(Icons.calendar_today_outlined), label: 'Daily Schedule'),
          NavigationDestination(icon: Icon(Icons.grid_view_outlined), label: 'Weekly Matrix'),
          NavigationDestination(icon: Icon(Icons.bar_chart_outlined), label: 'Monthly Dash'),
        ],
      ),
    );
  }
}
