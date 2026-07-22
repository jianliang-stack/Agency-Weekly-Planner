import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../constants/app_constants.dart';
import '../models/planner_model.dart';
import '../providers/session_provider.dart';
import '../providers/workspace_provider.dart';
import '../services/report_service.dart';
import '../theme/app_theme.dart';
import '../utils/time_block.dart';
import '../utils/ui_guard.dart';
import '../utils/week_utils.dart';
import '../widgets/report_dialog.dart';

enum _ScheduleView { day, week, month }

class DailyPlannerScreen extends StatefulWidget {
  const DailyPlannerScreen({super.key});

  @override
  State<DailyPlannerScreen> createState() => _DailyPlannerScreenState();
}

class _DailyPlannerScreenState extends State<DailyPlannerScreen> {
  String? _syncedKey;
  List<String> _activityCodes = [];
  List<TextEditingController> _remarkControllers = [];
  _ScheduleView _view = _ScheduleView.day;

  void _syncFromWorkspace(WorkspaceProvider workspace) {
    for (final c in _remarkControllers) {
      c.dispose();
    }
    final slots = workspace.plannerWeek.days[workspace.plannerDay] ?? [for (final h in kPlannerHours) PlannerSlot(hour: h)];
    _activityCodes = [for (final s in slots) s.activityCode];
    _remarkControllers = [for (final s in slots) TextEditingController(text: s.remarks)];
  }

  @override
  void dispose() {
    for (final c in _remarkControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _saveAndReport(WorkspaceProvider workspace) async {
    // Carries the existing `done` flag through — this screen has no checklist
    // UI of its own (that's AdvisorDashboardScreen's "Today's Schedule"), so
    // it must not silently reset completion state when saving activity/remarks edits.
    final existing = workspace.plannerWeek.days[workspace.plannerDay] ?? const <PlannerSlot>[];
    final slots = [
      for (var i = 0; i < kPlannerHours.length; i++)
        PlannerSlot(
          hour: kPlannerHours[i],
          activityCode: _activityCodes[i],
          remarks: _remarkControllers[i].text,
          done: i < existing.length ? existing[i].done : false,
        ),
    ];
    await runGuarded(
      context,
      () => workspace.savePlannerDay(workspace.plannerDay, slots),
      successMessage: 'Planner saved.',
    );
    if (!mounted) return;
    await showReportDialog(
      context,
      ReportService().plannerReport(weekId: workspace.plannerWeekId, day: workspace.plannerDay, week: workspace.plannerWeek),
    );
  }

  void _jumpToDay(String weekId, String day) {
    final workspace = context.read<WorkspaceProvider>();
    if (weekId != workspace.plannerWeekId) {
      workspace.changePlannerWeek(weekId);
    }
    workspace.setPlannerDay(day);
    setState(() => _view = _ScheduleView.day);
  }

  @override
  Widget build(BuildContext context) {
    final workspace = context.watch<WorkspaceProvider>();
    final session = context.watch<SessionProvider>();
    final canEdit = session.canEdit(FieldScope.generalData);

    final key = '${workspace.plannerWeekId}_${workspace.plannerDay}';
    if (key != _syncedKey) {
      _syncedKey = key;
      _syncFromWorkspace(workspace);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 12,
            children: [
              Text('Daily Schedule Planner',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              SegmentedButton<_ScheduleView>(
                segments: const [
                  ButtonSegment(value: _ScheduleView.day, label: Text('Day'), icon: Icon(Icons.view_day_outlined)),
                  ButtonSegment(value: _ScheduleView.week, label: Text('Week'), icon: Icon(Icons.view_week_outlined)),
                  ButtonSegment(
                      value: _ScheduleView.month, label: Text('Month'), icon: Icon(Icons.calendar_view_month_outlined)),
                ],
                selected: {_view},
                onSelectionChanged: (selection) => setState(() => _view = selection.first),
              ),
            ],
          ),
          const SizedBox(height: 20),
          switch (_view) {
            _ScheduleView.day => _buildDayView(workspace, canEdit),
            _ScheduleView.week => _WeekGridView(workspace: workspace, onSelectDay: (day) => _jumpToDay(workspace.plannerWeekId, day)),
            _ScheduleView.month => _MonthGridView(workspace: workspace, onSelectDay: _jumpToDay),
          },
        ],
      ),
    );
  }

  Widget _buildDayView(WorkspaceProvider workspace, bool canEdit) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                _WeekSelector(workspace: workspace),
                ElevatedButton.icon(
                  onPressed: () => _saveAndReport(workspace),
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: const Text('Save & Report'),
                ),
              ],
            ),
            const Divider(height: 30),
            Wrap(
              spacing: 8,
              children: [
                for (final day in kPlannerDays)
                  ChoiceChip(
                    label: Text(day),
                    selected: workspace.plannerDay == day,
                    onSelected: (_) => workspace.setPlannerDay(day),
                    selectedColor: AppColors.accent,
                    labelStyle: TextStyle(
                      color: workspace.plannerDay == day ? Colors.white : AppColors.textMuted,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              runSpacing: 4,
              children: [
                Text('Viewing: ${workspace.plannerDay}',
                    style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.bold)),
                Text('Week: ${workspace.plannerWeekId} ${weekRangeLabel(workspace.plannerWeekId)}',
                    style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.bold, fontSize: 13)),
              ],
            ),
            const SizedBox(height: 12),
            for (final block in DayTimeBlock.values) _timeBlockSection(block, canEdit),
          ],
        ),
      ),
    );
  }

  Widget _timeBlockSection(DayTimeBlock block, bool canEdit) {
    final indices = [
      for (var i = 0; i < kPlannerHours.length; i++)
        if (timeBlockForHour(kPlannerHours[i]) == block) i,
    ];
    if (indices.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: block.background, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(block.icon, size: 18, color: AppColors.textMain),
              const SizedBox(width: 6),
              Text(block.label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 8),
          for (final i in indices) _plannerRow(i, canEdit),
        ],
      ),
    );
  }

  Widget _plannerRow(int index, bool canEdit) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
      child: Row(
        children: [
          SizedBox(width: 90, child: Text(kPlannerHours[index], style: const TextStyle(fontWeight: FontWeight.bold))),
          SizedBox(
            width: 230,
            child: DropdownButtonFormField<String>(
              initialValue: _activityCodes[index],
              isDense: true,
              isExpanded: true,
              decoration: const InputDecoration(isDense: true),
              items: [
                for (final a in kPlannerActivities)
                  DropdownMenuItem(
                    value: a.code,
                    child: Text(a.label, overflow: TextOverflow.ellipsis, maxLines: 1),
                  ),
              ],
              onChanged: canEdit ? (v) => setState(() => _activityCodes[index] = v!) : null,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: TextField(
              controller: _remarkControllers[index],
              enabled: canEdit,
              decoration: const InputDecoration(isDense: true, hintText: 'Remarks...'),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekSelector extends StatelessWidget {
  final WorkspaceProvider workspace;
  const _WeekSelector({required this.workspace});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: () => workspace.changePlannerWeek(shiftWeek(workspace.plannerWeekId, -1)),
        ),
        Text(
          '${workspace.plannerWeekId}  ${weekRangeLabel(workspace.plannerWeekId)}',
          style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accent),
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          onPressed: () => workspace.changePlannerWeek(shiftWeek(workspace.plannerWeekId, 1)),
        ),
        TextButton(
          onPressed: () => workspace.changePlannerWeek(currentWeekId()),
          child: const Text('Today'),
        ),
      ],
    );
  }
}

/// Read-only overview of the currently-selected week: one column per weekday,
/// one row per hour slot, color-coded by time block. Tapping a day header
/// jumps back into the editable Day view for that day.
class _WeekGridView extends StatelessWidget {
  final WorkspaceProvider workspace;
  final ValueChanged<String> onSelectDay;
  const _WeekGridView({required this.workspace, required this.onSelectDay});

  @override
  Widget build(BuildContext context) {
    final week = workspace.plannerWeek;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _WeekSelector(workspace: workspace),
            const SizedBox(height: 4),
            Text('Week: ${workspace.plannerWeekId} ${weekRangeLabel(workspace.plannerWeekId)}',
                style: const TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                columns: [
                  const DataColumn(label: Text('Hour')),
                  for (final day in kPlannerDays)
                    DataColumn(
                      label: InkWell(
                        onTap: () => onSelectDay(day),
                        child: Text(day, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accent)),
                      ),
                    ),
                ],
                rows: [
                  for (var i = 0; i < kPlannerHours.length; i++)
                    DataRow(cells: [
                      DataCell(Text(kPlannerHours[i], style: const TextStyle(fontSize: 12))),
                      for (final day in kPlannerDays)
                        DataCell(Container(
                          alignment: Alignment.center,
                          width: 44,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          decoration: BoxDecoration(
                            color: timeBlockForHour(kPlannerHours[i]).background,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            (week.days[day] ?? const [])[i].activityCode.isEmpty
                                ? '—'
                                : week.days[day]![i].activityCode,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        )),
                    ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Calendar grid for a whole month, fetched (not live-subscribed) one week
/// doc at a time since a month spans several plannerWeeks/{weekId} docs.
/// Each day cell shows how many slots are scheduled; tapping a weekday
/// (Mon-Fri, matching the planner's own day tabs) jumps to the Day view.
class _MonthGridView extends StatefulWidget {
  final WorkspaceProvider workspace;
  final void Function(String weekId, String day) onSelectDay;
  const _MonthGridView({required this.workspace, required this.onSelectDay});

  @override
  State<_MonthGridView> createState() => _MonthGridViewState();
}

class _MonthGridViewState extends State<_MonthGridView> {
  late DateTime _visibleMonth;
  late Future<Map<String, PlannerWeekModel>> _weeksFuture;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _visibleMonth = DateTime(now.year, now.month, 1);
    _weeksFuture = _loadMonth();
  }

  Future<Map<String, PlannerWeekModel>> _loadMonth() async {
    final daysInMonth = DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;
    final weekIds = <String>{
      for (var d = 1; d <= daysInMonth; d++) isoWeekId(DateTime(_visibleMonth.year, _visibleMonth.month, d)),
    };
    final entries = await Future.wait(
      weekIds.map((id) async => MapEntry(id, await widget.workspace.fetchPlannerWeek(id))),
    );
    return Map.fromEntries(entries);
  }

  void _shiftMonth(int delta) {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + delta, 1);
      _weeksFuture = _loadMonth();
    });
  }

  void _goToCurrentMonth() {
    final now = DateTime.now();
    setState(() {
      _visibleMonth = DateTime(now.year, now.month, 1);
      _weeksFuture = _loadMonth();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => _shiftMonth(-1)),
                    Text(
                      DateFormat('MMMM yyyy').format(_visibleMonth),
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.accent, fontSize: 16),
                    ),
                    IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => _shiftMonth(1)),
                  ],
                ),
                TextButton(onPressed: _goToCurrentMonth, child: const Text('This Month')),
              ],
            ),
            const SizedBox(height: 16),
            FutureBuilder<Map<String, PlannerWeekModel>>(
              future: _weeksFuture,
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                return _buildCalendar(snapshot.data!);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendar(Map<String, PlannerWeekModel> weeks) {
    final daysInMonth = DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;
    final leadingBlanks = _visibleMonth.weekday - 1; // Dart weekday: Mon=1..Sun=7

    return Column(
      children: [
        Row(
          children: [
            for (final label in kMatrixDays)
              Expanded(
                child: Center(
                  child: Text(label,
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textMuted, fontSize: 12)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 1.1,
          ),
          itemCount: leadingBlanks + daysInMonth,
          itemBuilder: (context, index) {
            if (index < leadingBlanks) return const SizedBox.shrink();
            final dayNum = index - leadingBlanks + 1;
            final date = DateTime(_visibleMonth.year, _visibleMonth.month, dayNum);
            final weekId = isoWeekId(date);
            final weekdayName = kMatrixDays[date.weekday - 1];
            final isPlannerDay = kPlannerDays.contains(weekdayName);
            final slots = weeks[weekId]?.days[weekdayName] ?? const <PlannerSlot>[];
            final scheduledCount = slots.where((s) => !s.isEmpty).length;
            final now = DateTime.now();
            final isToday = date.year == now.year && date.month == now.month && date.day == now.day;

            return _MonthDayCell(
              dayNum: dayNum,
              scheduledCount: scheduledCount,
              isToday: isToday,
              enabled: isPlannerDay,
              onTap: isPlannerDay ? () => widget.onSelectDay(weekId, weekdayName) : null,
            );
          },
        ),
      ],
    );
  }
}

class _MonthDayCell extends StatelessWidget {
  final int dayNum;
  final int scheduledCount;
  final bool isToday;
  final bool enabled;
  final VoidCallback? onTap;
  const _MonthDayCell({
    required this.dayNum,
    required this.scheduledCount,
    required this.isToday,
    required this.enabled,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: !enabled
              ? AppColors.background
              : (scheduledCount > 0 ? AppColors.successBg : AppColors.surface),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isToday ? AppColors.accent : AppColors.border, width: isToday ? 1.5 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$dayNum',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: enabled ? AppColors.textMain : AppColors.textMuted,
                )),
            const Spacer(),
            if (enabled && scheduledCount > 0)
              Text('$scheduledCount slot${scheduledCount == 1 ? '' : 's'}',
                  style: const TextStyle(fontSize: 10, color: AppColors.successText, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}
