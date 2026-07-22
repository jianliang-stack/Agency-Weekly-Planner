import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/user_model.dart';
import '../models/user_role.dart';
import '../providers/session_provider.dart';
import '../theme/app_theme.dart';

class _NavDestination {
  final String path;
  final String label;
  final IconData icon;
  const _NavDestination(this.path, this.label, this.icon);
}

List<_NavDestination> _destinationsFor(UserRole role) {
  return [
    if (role.isAdvisor) const _NavDestination('/home', 'My Dashboard', Icons.dashboard_outlined),
    const _NavDestination('/project100', 'Project 100', Icons.groups_outlined),
    const _NavDestination('/planner', 'Daily Schedule', Icons.calendar_today_outlined),
    const _NavDestination('/matrix', 'Weekly Matrix', Icons.grid_view_outlined),
    const _NavDestination('/dashboard', 'Monthly Dash', Icons.bar_chart_outlined),
    if (role.isAdmin) const _NavDestination('/admin', 'Approvals', Icons.admin_panel_settings_outlined),
  ];
}

/// Root authenticated shell: persistent sidebar (role badge, manager team
/// switcher, nav, logout) around whichever module route go_router mounts as
/// `child`. Replaces the fixed <div class="sidebar"> in the original.
class HomeShell extends StatelessWidget {
  final Widget child;
  const HomeShell({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>();
    final profile = session.profile;
    if (profile == null) return const SizedBox.shrink(); // router guard keeps this from being reachable

    return Scaffold(
      body: Row(
        children: [
          SizedBox(
            width: 260,
            child: Column(
              children: [
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Image.asset('media/ASM LOGO.png', height: 48, fit: BoxFit.contain),
                ),
                const SizedBox(height: 18),
                _RoleBadge(profile: profile, session: session),
                if (profile.role.isManager) _TeamSwitcher(session: session),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView(
                    children: [
                      for (final d in _destinationsFor(profile.role))
                        _NavButton(
                          destination: d,
                          selected: GoRouterState.of(context).uri.toString().startsWith(d.path),
                          onTap: () => context.go(d.path),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                  child: ListTile(
                    leading: const Icon(Icons.logout, color: AppColors.dangerText),
                    title: const Text('Logout', style: TextStyle(color: AppColors.dangerText)),
                    onTap: () => context.read<SessionProvider>().signOut(),
                  ),
                ),
              ],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final _NavDestination destination;
  final bool selected;
  final VoidCallback onTap;
  const _NavButton({required this.destination, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFEFF6FF) : null,
        border: selected ? const Border(right: BorderSide(color: AppColors.accent, width: 4)) : null,
      ),
      // ListTile's InkWell paints onto the nearest Material ancestor — without
      // this, the splash/highlight can render behind or bleed past this
      // Container's own BoxDecoration instead of clipping to it correctly.
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          leading: Icon(destination.icon, color: selected ? AppColors.accent : AppColors.textMuted),
          title: Text(
            destination.label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? AppColors.accent : AppColors.textMain,
              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}

/// Card-style identity block, top-left of the sidebar directly beneath the
/// logo: a larger avatar with the name prominent and role/agency stacked
/// underneath — replaces the old cramped three-line Agency/User/Role text
/// block.
class _RoleBadge extends StatelessWidget {
  final UserModel profile;
  final SessionProvider session;
  const _RoleBadge({required this.profile, required this.session});

  @override
  Widget build(BuildContext context) {
    final initial = profile.username.trim().isEmpty ? '?' : profile.username.trim()[0].toUpperCase();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFE0E7FF), borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: AppColors.accent,
            child: Text(initial, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20)),
          ),
          const SizedBox(height: 10),
          Text(
            profile.username,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFF3730A3), fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 2),
          Text(
            '${profile.role.label} • ${profile.agencyId}',
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFF4C4F9E), fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _TeamSwitcher extends StatelessWidget {
  final SessionProvider session;
  const _TeamSwitcher({required this.session});

  @override
  Widget build(BuildContext context) {
    final team = session.team;
    final selectedUid = session.isViewingOther ? session.viewingProfile?.uid : 'self';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'TEAM VIEW (MANAGER)',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accent),
            ),
            const SizedBox(height: 6),
            DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: selectedUid,
                items: [
                  const DropdownMenuItem(value: 'self', child: Text('My Planner', style: TextStyle(fontSize: 13))),
                  for (final advisor in team)
                    DropdownMenuItem(
                      value: advisor.uid,
                      child: Text('Advisor: ${advisor.username}', style: const TextStyle(fontSize: 13)),
                    ),
                ],
                onChanged: (value) {
                  if (value == null || value == 'self') {
                    session.switchViewTo(null);
                  } else {
                    final advisor = team.firstWhere((a) => a.uid == value);
                    session.switchViewTo(advisor);
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
