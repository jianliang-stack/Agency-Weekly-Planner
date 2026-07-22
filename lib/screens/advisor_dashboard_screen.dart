import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../constants/app_constants.dart';
import '../models/meeting_log_model.dart';
import '../models/planner_model.dart';
import '../models/prospect_model.dart';
import '../models/user_model.dart';
import '../providers/session_provider.dart';
import '../providers/workspace_provider.dart';
import '../services/calendar_conflict_service.dart';
import '../theme/app_theme.dart';
import '../utils/production_metrics.dart';
import '../utils/ui_guard.dart';
import '../widgets/workspace_gate.dart';
import 'project100_screen.dart' show openAddProspectSheet;

/// Soft grey-blue progress-track color used throughout this screen's bars —
/// distinct from AppColors.border (plain slate) for a slightly warmer,
/// "premium" feel against the blue accent fills.
const _trackColor = Color(0xFFDCE6F5);

/// Advisor-only main dashboard: production pacing against the Malaysia MDRT
/// 2027 tiers (see kMdrtTiers), today's schedule as a checklist, a meeting
/// check-in log, and a daily-engagement streak. See
/// lib/services/calendar_conflict_service.dart for the Google Calendar
/// integration this screen's check-in form demos against a mock provider.
class AdvisorDashboardScreen extends StatelessWidget {
  const AdvisorDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final workspace = context.watch<WorkspaceProvider>();
    final session = context.watch<SessionProvider>();

    // Note: the daily check-in streak is evaluated automatically inside
    // WorkspaceProvider the moment the real EngagementModel loads from
    // Firestore, not from here — see _evaluateDailyCheckIn's doc comment.

    return WorkspaceGate(
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.all(30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (session.profile != null)
              _DashboardHeader(profile: session.profile!, streak: workspace.engagement.currentStreak),
            const SizedBox(height: 25),
            _JourneyStatusBar(workspace: workspace),
            const SizedBox(height: 25),
            _MdrtMilestoneTracker(workspace: workspace),
            const SizedBox(height: 25),
            // Deliberately not IntrinsicHeight/stretch here — unlike the
            // MDRT cards above (symmetric content), this checklist can be
            // very short while the check-in form is a full multi-field
            // form; forcing equal heights either clips the form or wastes
            // space, so each card just sizes to its own natural height.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 4, child: _TodayScheduleChecklist(workspace: workspace)),
                const SizedBox(width: 15),
                Expanded(flex: 5, child: _MeetingCheckInCard(workspace: workspace)),
              ],
            ),
            const SizedBox(height: 25),
            _RecentMeetingLogsCard(workspace: workspace),
          ],
        ),
      ),
    );
  }
}

/// Greeting + live day-of-year timeline + streak badge — "active timeline
/// component tracking the current time" from the spec, kept lightweight
/// (a 60s Timer, not a per-second clock) since only the date matters here.
class _DashboardHeader extends StatefulWidget {
  final UserModel profile;
  final int streak;
  const _DashboardHeader({required this.profile, required this.streak});

  @override
  State<_DashboardHeader> createState() => _DashboardHeaderState();
}

class _DashboardHeaderState extends State<_DashboardHeader> {
  late DateTime _now = DateTime.now();
  late final Timer _timer = Timer.periodic(const Duration(minutes: 1), (_) {
    if (mounted) setState(() => _now = DateTime.now());
  });

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String get _greeting {
    final h = _now.hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final startOfYear = DateTime(_now.year, 1, 1);
    final startOfNextYear = DateTime(_now.year + 1, 1, 1);
    final dayOfYear = _now.difference(startOfYear).inDays + 1;
    final totalDays = startOfNextYear.difference(startOfYear).inDays;
    final yearFraction = dayOfYear / totalDays;

    // Profile/role identity now lives in the sidebar (home_shell.dart's
    // _RoleBadge, top-left beneath the logo) — this header only needs the
    // greeting/timeline and the streak badge.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$_greeting, ${widget.profile.username}',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(
                'Day $dayOfYear of $totalDays in ${_now.year} — ${(yearFraction * 100).toStringAsFixed(0)}% through the year',
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        _StreakBadge(streak: widget.streak),
      ],
    );
  }
}

/// TikTok/Snapchat-style daily engagement streak — flame icon + count,
/// stars mark every 7-day milestone.
class _StreakBadge extends StatelessWidget {
  final int streak;
  const _StreakBadge({required this.streak});

  @override
  Widget build(BuildContext context) {
    final milestoneStars = streak ~/ 7;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFFFEDD5), Color(0xFFFEF3C7)]),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFBBF24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.local_fire_department, color: Color(0xFFF97316), size: 26),
          const SizedBox(width: 8),
          Text('$streak', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: Color(0xFF9A3412))),
          const SizedBox(width: 4),
          const Text('day streak', style: TextStyle(fontSize: 12, color: Color(0xFF9A3412), fontWeight: FontWeight.w600)),
          if (milestoneStars > 0) ...[
            const SizedBox(width: 8),
            for (var i = 0; i < milestoneStars.clamp(0, 5); i++)
              const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 18),
          ],
        ],
      ),
    );
  }
}

/// FYP / FYC / TPC progress bars against the advisor's currently-selected
/// MDRT tier (workspace.engagement.targetTierId), with loss-aversion color
/// and text framing driven by production_metrics.dart's pace engine.
class _JourneyStatusBar extends StatelessWidget {
  final WorkspaceProvider workspace;
  const _JourneyStatusBar({required this.workspace});

  @override
  Widget build(BuildContext context) {
    final tier = mdrtTierById(workspace.engagement.targetTierId);
    final production = ProductionSnapshot.fromPolicies(workspace.policies);

    final fypPace = calculatePace(annualTarget: tier.income, actual: production.fyp);
    final fycPace = calculatePace(annualTarget: tier.commission, actual: production.fyc);
    final tpcPace = calculatePace(annualTarget: tier.premium, actual: production.tpc);

    final cards = [
      _JourneyMetricCard(label: 'FYP', fullLabel: 'First Year Premium', pace: fypPace),
      _JourneyMetricCard(label: 'FYC', fullLabel: 'First Year Commission', pace: fycPace),
      _JourneyMetricCard(label: 'TPC', fullLabel: 'Total Premium Collection', pace: tpcPace),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Overview Journey Status', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Text('Chasing: ${tier.label}', style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.bold, fontSize: 12.5)),
              ],
            ),
            const SizedBox(height: 20),
            // Responsive 3-column grid: side-by-side once there's room for
            // all three cards to breathe, stacked on narrow viewports.
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 820) {
                  return IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < cards.length; i++) ...[
                          if (i > 0) const SizedBox(width: 15),
                          Expanded(child: cards[i]),
                        ],
                      ],
                    ),
                  );
                }
                return Column(
                  children: [for (final c in cards) ...[c, const SizedBox(height: 15)]],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// One metric's card: big comma-formatted figure above a thin pill-shaped
/// progress bar, with a compact state-tag badge (not a full-width banner).
class _JourneyMetricCard extends StatelessWidget {
  final String label;
  final String fullLabel;
  final PaceResult pace;
  const _JourneyMetricCard({required this.label, required this.fullLabel, required this.pace});

  @override
  Widget build(BuildContext context) {
    final color = pace.status.color;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text('$label · $fullLabel',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
              ),
              const SizedBox(width: 6),
              _PaceBadge(status: pace.status),
            ],
          ),
          const SizedBox(height: 8),
          Text(formatRM(pace.actual), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.textMain)),
          Text('of ${formatRM(pace.annualTarget)} target',
              style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Stack(
              children: [
                Container(height: 10, color: _trackColor),
                FractionallySizedBox(widthFactor: pace.progressFraction, child: Container(height: 10, color: color)),
                // Prorated-target marker: where the advisor "should" be today.
                Align(
                  alignment: Alignment(pace.fractionOfYearElapsed * 2 - 1, 0),
                  child: Container(width: 2, height: 10, color: AppColors.primary.withValues(alpha: 0.35)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(paceLossMessage(label, pace), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}

/// Sleek, compact state tag — replaces the old full-width colored banner.
class _PaceBadge extends StatelessWidget {
  final PaceStatus status;
  const _PaceBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: status.background, borderRadius: BorderRadius.circular(20)),
      child: Text('${status.badgeEmoji} ${status.badgeLabel}',
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: status.color)),
    );
  }
}

/// Tier selector + "Approaching Milestone" bars for Commission / Income /
/// Premium, each plotted on a single 0..TOT scale with tick marks at every
/// tier threshold so the advisor can see exactly how far the next tier is.
class _MdrtMilestoneTracker extends StatelessWidget {
  final WorkspaceProvider workspace;
  const _MdrtMilestoneTracker({required this.workspace});

  @override
  Widget build(BuildContext context) {
    final tier = mdrtTierById(workspace.engagement.targetTierId);
    final production = ProductionSnapshot.fromPolicies(workspace.policies);
    final commissionPace = calculatePace(annualTarget: tier.commission, actual: production.fyc);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('MDRT Milestone Tracker — Malaysia 2027 (2026 Production)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 4),
            const Text('Extracted from the Malaysia MDRT 2027 requirement table.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              children: [
                for (final t in kMdrtTiers)
                  ChoiceChip(
                    label: Text(t.shortLabel),
                    selected: tier.id == t.id,
                    onSelected: (_) => workspace.setMdrtTargetTier(t.id),
                    selectedColor: AppColors.accent,
                    labelStyle: TextStyle(
                      color: tier.id == t.id ? Colors.white : AppColors.textMuted,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: commissionPace.status.background, borderRadius: BorderRadius.circular(8)),
              child: Text(mdrtLossMessage(tier, commissionPace),
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: commissionPace.status.color)),
            ),
            const SizedBox(height: 20),
            _MilestoneBar(metricLabel: 'Commission (FYC)', actual: production.fyc, getThreshold: (t) => t.commission, color: commissionPace.status.color),
            const SizedBox(height: 20),
            _MilestoneBar(metricLabel: 'Income (FYP)', actual: production.fyp, getThreshold: (t) => t.income, color: commissionPace.status.color),
            const SizedBox(height: 20),
            _MilestoneBar(metricLabel: 'Premium (TPC)', actual: production.tpc, getThreshold: (t) => t.premium, color: commissionPace.status.color),
          ],
        ),
      ),
    );
  }
}

class _MilestoneBar extends StatelessWidget {
  final String metricLabel;
  final double actual;
  final double Function(MdrtTier) getThreshold;
  final Color color;
  const _MilestoneBar({required this.metricLabel, required this.actual, required this.getThreshold, required this.color});

  @override
  Widget build(BuildContext context) {
    final totThreshold = getThreshold(kMdrtTiers.last);
    final fraction = totThreshold <= 0 ? 0.0 : (actual / totThreshold).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(metricLabel, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: AppColors.textMuted)),
        const SizedBox(height: 2),
        Text(formatRM(actual), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textMain)),
        const SizedBox(height: 10),
        SizedBox(
          height: 26,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    top: 6,
                    left: 0,
                    right: 0,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Stack(
                        children: [
                          Container(height: 12, color: _trackColor),
                          FractionallySizedBox(widthFactor: fraction, child: Container(height: 12, color: color)),
                        ],
                      ),
                    ),
                  ),
                  for (final t in kMdrtTiers)
                    Positioned(
                      left: (constraints.maxWidth * (getThreshold(t) / totThreshold)).clamp(0.0, constraints.maxWidth) - 14,
                      top: 0,
                      child: Tooltip(
                        message: '${t.shortLabel}: ${formatRM(getThreshold(t))}',
                        child: Column(
                          children: [
                            Container(width: 2, height: 18, color: AppColors.primary.withValues(alpha: 0.5)),
                            Text(t.shortLabel, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppColors.textMuted)),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Today's PlannerSlots (from WorkspaceProvider.todayPlannerWeek, NOT the
/// Daily Schedule Planner's navigable plannerWeek) rendered as a Todoist-style
/// tick list.
class _TodayScheduleChecklist extends StatelessWidget {
  final WorkspaceProvider workspace;
  const _TodayScheduleChecklist({required this.workspace});

  ScheduleConflict? _conflictFor(PlannerSlot slot, List<CalendarBusySlot> events) {
    final range = TimeBlockConflictChecker.hourSlotRange(DateTime.now(), slot.hour);
    if (range == null) return null;
    for (final event in events) {
      if (range.$1.isBefore(event.end) && event.start.isBefore(range.$2)) {
        return ScheduleConflict(internalSlot: slot, externalEvent: event);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final calendar = context.watch<GoogleCalendarConnection>();
    final today = DateTime.now();
    final todayKey = kMatrixDays[today.weekday - 1];
    final slots = workspace.todayPlannerWeek.days[todayKey] ?? const <PlannerSlot>[];
    final scheduled = [
      for (var i = 0; i < slots.length; i++)
        if (!slots[i].isEmpty) (index: i, slot: slots[i]),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Today's Schedule", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                _GoogleCalendarConnectButton(calendar: calendar),
              ],
            ),
            const SizedBox(height: 4),
            Text(todayKey, style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
            const SizedBox(height: 14),
            if (scheduled.isEmpty)
              const _EmptyScheduleState()
            else
              for (final item in scheduled)
                _ScheduleChecklistRow(
                  slot: item.slot,
                  conflict: calendar.isConnected ? _conflictFor(item.slot, calendar.todayEvents) : null,
                  onChanged: (done) => workspace.toggleTodayScheduleItem(todayKey, item.index, done),
                ),
            if (calendar.isConnected) ...[
              const Divider(height: 28),
              _GoogleCalendarEventsList(calendar: calendar),
            ],
          ],
        ),
      ),
    );
  }
}

/// Compact connect/connected indicator — the entry point for the real
/// Google Calendar integration (see calendar_conflict_service.dart).
class _GoogleCalendarConnectButton extends StatelessWidget {
  final GoogleCalendarConnection calendar;
  const _GoogleCalendarConnectButton({required this.calendar});

  Future<void> _connect(BuildContext context) async {
    try {
      await calendar.connect();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not connect Google Calendar: $e'), backgroundColor: AppColors.dangerText),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (calendar.isConnected) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle, size: 14, color: AppColors.successText),
          const SizedBox(width: 4),
          Flexible(
            child: Text(calendar.connectedEmail ?? 'Connected',
                overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
          ),
          IconButton(
            icon: const Icon(Icons.link_off, size: 16),
            tooltip: 'Disconnect Google Calendar',
            onPressed: calendar.disconnect,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          ),
        ],
      );
    }
    return TextButton.icon(
      onPressed: () => _connect(context),
      icon: const Icon(Icons.event_outlined, size: 16),
      label: const Text('Connect Google Calendar', style: TextStyle(fontSize: 12)),
      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
    );
  }
}

/// Today's real Google Calendar events, fetched read-only via
/// GoogleCalendarConnection once the advisor has connected.
class _GoogleCalendarEventsList extends StatelessWidget {
  final GoogleCalendarConnection calendar;
  const _GoogleCalendarEventsList({required this.calendar});

  @override
  Widget build(BuildContext context) {
    if (calendar.isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(minHeight: 3),
      );
    }
    if (calendar.error != null) {
      return Text(calendar.error!, style: const TextStyle(color: AppColors.dangerText, fontSize: 12));
    }
    final events = calendar.todayEvents;
    final timeFormat = DateFormat('h:mm a');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('GOOGLE CALENDAR TODAY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted)),
        const SizedBox(height: 8),
        if (events.isEmpty)
          const Text('No events on your Google Calendar today.', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5))
        else
          for (final event in events)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.event_outlined, size: 14, color: AppColors.textMuted),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 110,
                    child: Text('${timeFormat.format(event.start)} – ${timeFormat.format(event.end)}',
                        style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
                  ),
                  Expanded(child: Text(event.title, style: const TextStyle(fontSize: 12.5))),
                ],
              ),
            ),
      ],
    );
  }
}

class _ScheduleChecklistRow extends StatelessWidget {
  final PlannerSlot slot;
  final ScheduleConflict? conflict;
  final ValueChanged<bool> onChanged;
  const _ScheduleChecklistRow({required this.slot, this.conflict, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!slot.done),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
        decoration: conflict == null
            ? null
            : BoxDecoration(
                color: AppColors.dangerBg,
                borderRadius: BorderRadius.circular(8),
                border: const Border(left: BorderSide(color: AppColors.dangerText, width: 3)),
              ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Checkbox(value: slot.done, onChanged: (v) => onChanged(v ?? false)),
                SizedBox(width: 64, child: Text(slot.hour, style: const TextStyle(fontSize: 12, color: AppColors.textMuted))),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        slot.activityLabel,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          decoration: slot.done ? TextDecoration.lineThrough : null,
                          color: slot.done ? AppColors.textMuted : AppColors.textMain,
                        ),
                      ),
                      if (slot.remarks.isNotEmpty)
                        Text(slot.remarks, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                    ],
                  ),
                ),
              ],
            ),
            if (conflict != null)
              Padding(
                padding: const EdgeInsets.only(left: 80, bottom: 4),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, size: 13, color: AppColors.dangerText),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text('Collides with "${conflict!.externalEvent.title}" on Google Calendar',
                          style: const TextStyle(fontSize: 11, color: AppColors.dangerText, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Inviting empty state instead of a plain "nothing scheduled" line — the
/// button routes to the Daily Schedule Planner, which is where slots for
/// today actually get created (this dashboard's checklist is a view over
/// the same plannerWeeks/{weekId} doc, not a separate scheduling flow).
class _EmptyScheduleState extends StatelessWidget {
  const _EmptyScheduleState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Column(
        children: [
          Icon(Icons.event_available_outlined, size: 42, color: AppColors.textMuted.withValues(alpha: 0.6)),
          const SizedBox(height: 10),
          const Text('Nothing scheduled for today yet.', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: () => context.go('/planner'),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Schedule a Meeting'),
          ),
        ],
      ),
    );
  }
}

/// Meeting lifecycle check-in: stage, notes, photo attachment slots (local
/// preview only — see MeetingLogModel's doc comment for why these aren't
/// wired to Firebase Storage yet), plus a live demo of the Google Calendar
/// conflict-check banner running against a seeded MockCalendarAvailabilityProvider.
class _MeetingCheckInCard extends StatefulWidget {
  final WorkspaceProvider workspace;
  const _MeetingCheckInCard({required this.workspace});

  @override
  State<_MeetingCheckInCard> createState() => _MeetingCheckInCardState();
}

class _MeetingCheckInCardState extends State<_MeetingCheckInCard> {
  final _formKey = GlobalKey<FormState>();
  // Owned by Autocomplete's fieldViewBuilder, not created/disposed here —
  // captured on build so _submit()/_reset() can read and clear it.
  TextEditingController? _nameFieldController;
  final _notesController = TextEditingController();
  MeetingStage _stage = MeetingStage.presentation;
  String _hour = kPlannerHours.first;
  final List<Uint8List> _photos = [];
  bool _submitting = false;
  List<ScheduleConflict> _conflicts = const [];

  // Cached in initState — calling context.read() again inside dispose() is
  // unsafe (the element tree can already be torn down by then, throwing
  // "Looking up a deactivated widget's ancestor is unsafe").
  late final GoogleCalendarConnection _calendarConnection;

  // Demo fallback for when no real Google account is connected yet, so the
  // conflict banner is still visible/testable. Once GoogleCalendarConnection
  // is connected (see _checkConflicts), that real data replaces this.
  static final _mockProvider = MockCalendarAvailabilityProvider(seedEvents: [
    CalendarBusySlot(
      start: DateTime.now().copyWith(hour: 10, minute: 0, second: 0, millisecond: 0),
      end: DateTime.now().copyWith(hour: 11, minute: 0, second: 0, millisecond: 0),
      title: 'Busy (demo — connect Google Calendar above to use real events)',
    ),
  ]);

  @override
  void initState() {
    super.initState();
    _calendarConnection = context.read<GoogleCalendarConnection>();
    // Re-checks automatically whenever the shared connection's state changes
    // (connect/disconnect/refresh), not just when _hour changes locally.
    _calendarConnection.addListener(_checkConflicts);
    _checkConflicts();
  }

  @override
  void dispose() {
    _calendarConnection.removeListener(_checkConflicts);
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _checkConflicts() async {
    final provider = _calendarConnection.isConnected ? _calendarConnection : _mockProvider;
    final checker = TimeBlockConflictChecker(provider);
    final conflicts = await checker.findConflicts(
      day: DateTime.now(),
      internalSlots: [PlannerSlot(hour: _hour, activityCode: 'A')],
    );
    if (mounted) setState(() => _conflicts = conflicts);
  }

  Future<void> _addPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (mounted) setState(() => _photos.add(bytes));
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final name = _nameFieldController?.text.trim() ?? '';
    if (name.isEmpty) return;
    setState(() => _submitting = true);
    final success = await runGuarded(
      context,
      () => widget.workspace.logMeeting(MeetingLogModel(
        clientName: name,
        stage: _stage,
        notes: _notesController.text.trim(),
        photoAttachmentCount: _photos.length,
      )),
      successMessage: 'Meeting logged.',
    );
    if (!mounted) return;
    if (success) {
      _formKey.currentState!.reset();
      _nameFieldController?.clear();
      _notesController.clear();
      setState(() {
        _stage = MeetingStage.presentation;
        _photos.clear();
        _submitting = false;
      });
    } else {
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Meeting Check-In', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Autocomplete<ProspectModel>(
                      displayStringForOption: (p) => '${p.title} ${p.name}',
                      optionsBuilder: (textValue) {
                        final query = textValue.text.trim().toLowerCase();
                        final prospects = widget.workspace.prospects;
                        if (query.isEmpty) return prospects;
                        return prospects.where((p) => p.name.toLowerCase().contains(query));
                      },
                      fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                        _nameFieldController = controller;
                        return TextFormField(
                          controller: controller,
                          focusNode: focusNode,
                          decoration: const InputDecoration(
                            labelText: 'CLIENT / PROSPECT NAME',
                            hintText: 'Search Project 100...',
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: IconButton.filledTonal(
                      onPressed: () => openAddProspectSheet(context),
                      icon: const Icon(Icons.person_add_alt_1, size: 20),
                      tooltip: 'Add a new prospect to Project 100',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SegmentedButton<MeetingStage>(
                segments: const [
                  ButtonSegment(value: MeetingStage.presentation, label: Text('Presentation')),
                  ButtonSegment(value: MeetingStage.followUp, label: Text('Follow-up')),
                  ButtonSegment(value: MeetingStage.closing, label: Text('Closing')),
                ],
                selected: {_stage},
                onSelectionChanged: (s) => setState(() => _stage = s.first),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<String>(
                  initialValue: _hour,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'TIME'),
                  items: [for (final h in kPlannerHours) DropdownMenuItem(value: h, child: Text(h))],
                  onChanged: (v) {
                    setState(() => _hour = v!);
                    _checkConflicts();
                  },
                ),
              ),
              if (_conflicts.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFF92400E)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Google Calendar conflict at $_hour: ${_conflicts.first.externalEvent.title}. Consider another slot before committing.',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'NOTES', hintText: 'What happened / next steps...'),
              ),
              const SizedBox(height: 14),
              const Text('REFERENCE PHOTOS', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final photo in _photos)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(photo, width: 64, height: 64, fit: BoxFit.cover),
                    ),
                  if (_photos.length < 3) _AddPhotoSlot(onTap: _addPhoto),
                ],
              ),
              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                      : const Text('Log Meeting'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddPhotoSlot extends StatelessWidget {
  final VoidCallback onTap;
  const _AddPhotoSlot({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: const DottedBox(
        child: SizedBox(
          width: 64,
          height: 64,
          child: Icon(Icons.add_a_photo_outlined, color: AppColors.textMuted, size: 22),
        ),
      ),
    );
  }
}

/// Plain dashed-look placeholder box (no external package needed — a simple
/// solid border reads clearly enough as an "empty attachment slot").
class DottedBox extends StatelessWidget {
  final Widget child;
  const DottedBox({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border, width: 1.5),
        borderRadius: BorderRadius.circular(8),
        color: AppColors.background,
      ),
      child: Center(child: child),
    );
  }
}

class _RecentMeetingLogsCard extends StatelessWidget {
  final WorkspaceProvider workspace;
  const _RecentMeetingLogsCard({required this.workspace});

  @override
  Widget build(BuildContext context) {
    final logs = workspace.meetingLogs;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Recent Check-Ins', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 14),
            if (logs.isEmpty)
              const Text('No meetings logged yet.', style: TextStyle(color: AppColors.textMuted))
            else
              for (final log in logs.take(8)) _MeetingLogRow(log: log, onDelete: () => workspace.deleteMeetingLog(log.id)),
          ],
        ),
      ),
    );
  }
}

class _MeetingLogRow extends StatelessWidget {
  final MeetingLogModel log;
  final VoidCallback onDelete;
  const _MeetingLogRow({required this.log, required this.onDelete});

  Color get _stageColor => switch (log.stage) {
        MeetingStage.presentation => AppColors.accent,
        MeetingStage.followUp => const Color(0xFFF59E0B),
        MeetingStage.closing => AppColors.successText,
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(8)),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: _stageColor.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
            child: Text(log.stage.label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _stageColor)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(log.clientName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                if (log.notes.isNotEmpty)
                  Text(log.notes, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
              ],
            ),
          ),
          if (log.photoAttachmentCount > 0) ...[
            const Icon(Icons.image_outlined, size: 14, color: AppColors.textMuted),
            const SizedBox(width: 3),
            Text('${log.photoAttachmentCount}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
            const SizedBox(width: 10),
          ],
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.dangerText),
            onPressed: onDelete,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
