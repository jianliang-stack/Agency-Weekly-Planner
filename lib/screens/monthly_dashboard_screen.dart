import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants/app_constants.dart';
import '../models/matrix_model.dart';
import '../models/policy_model.dart';
import '../providers/session_provider.dart';
import '../providers/workspace_provider.dart';
import '../services/report_service.dart';
import '../theme/app_theme.dart';
import '../utils/ui_guard.dart';
import '../utils/week_utils.dart';
import '../widgets/report_dialog.dart';
import '../widgets/workspace_gate.dart';

const _activityChartColors = [
  Color(0xFF3B82F6),
  Color(0xFF10B981),
  Color(0xFFF59E0B),
  Color(0xFFEF4444),
  Color(0xFF8B5CF6),
  Color(0xFF06B6D4),
];

class MonthlyDashboardScreen extends StatelessWidget {
  const MonthlyDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final workspace = context.watch<WorkspaceProvider>();
    final session = context.watch<SessionProvider>();
    final canEdit = session.canEdit(FieldScope.generalData);

    return WorkspaceGate(
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.all(30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Monthly Policies & Performance Dashboard',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            _PoliciesCard(canEdit: canEdit),
            const SizedBox(height: 25),
            _FinancialTargetsCard(canEdit: canEdit),
            const SizedBox(height: 25),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _fycChartCard(workspace)),
                  const SizedBox(width: 15),
                  Expanded(child: _activityChartCard(workspace)),
                ],
              ),
            ),
            const SizedBox(height: 25),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _PacingGaugeCard(workspace: workspace)),
                  const SizedBox(width: 15),
                  Expanded(child: _ConversionFunnelCard(workspace: workspace)),
                ],
              ),
            ),
            const SizedBox(height: 25),
            _ActivityHeatmapCard(key: ValueKey(workspace.currentUid), workspace: workspace),
          ],
        ),
      ),
    );
  }

  Widget _fycChartCard(WorkspaceProvider workspace) {
    final target = workspace.settings.targetFyc;
    final actual = workspace.actualFyc;
    final maxY = [target, actual, 1.0].reduce((a, b) => a > b ? a : b) * 1.2;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Target vs Actual (FYC)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 20),
            SizedBox(
              height: 220,
              child: BarChart(
                BarChartData(
                  maxY: maxY,
                  barGroups: [
                    BarChartGroupData(x: 0, barRods: [
                      BarChartRodData(toY: target, color: AppColors.border, width: 40),
                      BarChartRodData(toY: actual, color: AppColors.accent, width: 40),
                    ]),
                  ],
                  titlesData: const FlTitlesData(
                    bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 50)),
                  ),
                  gridData: const FlGridData(drawVerticalLine: false),
                  borderData: FlBorderData(show: false),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _legendDot(AppColors.border, 'Target'),
                const SizedBox(width: 20),
                _legendDot(AppColors.accent, 'Actual'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _activityChartCard(WorkspaceProvider workspace) {
    final matrix = workspace.matrixWeek;
    final entries = <MapEntry<String, int>>[];
    for (final act in kActivitiesList) {
      final total = kMatrixDays.fold(0, (sum, day) => sum + matrix.countFor(act.id, day));
      if (total > 0) entries.add(MapEntry(act.name, total));
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Weekly Activity Breakdown', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 20),
            SizedBox(
              height: 180,
              child: entries.isEmpty
                  ? const Center(child: Text('No efforts entered', style: TextStyle(color: AppColors.textMuted)))
                  : PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 30,
                        sections: [
                          for (var i = 0; i < entries.length; i++)
                            PieChartSectionData(
                              value: entries[i].value.toDouble(),
                              color: _activityChartColors[i % _activityChartColors.length],
                              title: '${entries[i].value}',
                              radius: 45,
                            ),
                        ],
                      ),
                    ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                for (var i = 0; i < entries.length; i++)
                  _legendDot(_activityChartColors[i % _activityChartColors.length], entries[i].key),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
      ],
    );
  }
}

/// Half-donut "speedometer" — fl_chart's PieChart has no gauge primitive, so
/// this uses the standard 3-section trick: a colored "achieved" arc, a grey
/// "remaining" arc, and a third transparent section exactly as large as the
/// other two combined, which pushes them into the top half of the circle.
class _PacingGaugeCard extends StatelessWidget {
  final WorkspaceProvider workspace;
  const _PacingGaugeCard({required this.workspace});

  @override
  Widget build(BuildContext context) {
    final target = workspace.settings.targetFyc;
    final actual = workspace.actualFyc;
    final rawFraction = target > 0 ? actual / target : 0.0;
    final fraction = rawFraction.clamp(0.0, 1.0);
    final onTrack = rawFraction >= 1.0;
    final progressColor = onTrack ? AppColors.successText : AppColors.accent;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('FYC Pacing', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 12),
            SizedBox(
              height: 170,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      startDegreeOffset: 180,
                      sectionsSpace: 0,
                      centerSpaceRadius: 55,
                      sections: [
                        PieChartSectionData(value: fraction * 100, color: progressColor, showTitle: false, radius: 26),
                        PieChartSectionData(
                            value: (1 - fraction) * 100, color: AppColors.border, showTitle: false, radius: 26),
                        PieChartSectionData(value: 100, color: Colors.transparent, showTitle: false, radius: 26),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 34),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${(rawFraction * 100).toStringAsFixed(0)}%',
                            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: progressColor)),
                        const Text('of target', style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'RM ${actual.toStringAsFixed(0)} of RM ${target.toStringAsFixed(0)} target',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _FunnelStage {
  final String label;
  final int count;
  final Color color;
  const _FunnelStage(this.label, this.count, this.color);
}

/// Leads -> Approach -> Presentation -> Close, pulled from real data across
/// two modules: Leads is the Project 100 prospect count, the other three are
/// this week's matrix activity totals.
class _ConversionFunnelCard extends StatelessWidget {
  final WorkspaceProvider workspace;
  const _ConversionFunnelCard({required this.workspace});

  @override
  Widget build(BuildContext context) {
    final stages = [
      _FunnelStage('Leads', workspace.prospects.length, AppColors.accent),
      _FunnelStage('Approach', workspace.matrixWeek.totalApproaches, const Color(0xFF10B981)),
      _FunnelStage('Presentation', workspace.matrixWeek.totalPresentations, const Color(0xFFF59E0B)),
      _FunnelStage('Close', workspace.matrixWeek.totalCasesClosed, const Color(0xFFEF4444)),
    ];
    final highest = stages.map((s) => s.count).fold(0, (a, b) => a > b ? a : b);
    final chartMaxY = highest <= 0 ? 1.0 : highest * 1.2;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Conversion Funnel (This Week)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 20),
            SizedBox(
              height: 200,
              child: BarChart(
                BarChartData(
                  maxY: chartMaxY,
                  barGroups: [
                    for (var i = 0; i < stages.length; i++)
                      BarChartGroupData(x: i, barRods: [
                        BarChartRodData(
                          toY: stages[i].count.toDouble(),
                          color: stages[i].color,
                          width: 34,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                        ),
                      ]),
                  ],
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 36)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 32,
                        getTitlesWidget: (value, meta) {
                          final i = value.toInt();
                          if (i < 0 || i >= stages.length) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(stages[i].label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          );
                        },
                      ),
                    ),
                  ),
                  gridData: const FlGridData(drawVerticalLine: false),
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(enabled: false),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [for (final s in stages) _legendDot(s.color, '${s.label}: ${s.count}')],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
      ],
    );
  }
}

/// GitHub-contributions-style heatmap: 10 weeks (columns) x 7 days (rows),
/// square-dot fl_chart ScatterChart colored by that day's matrix point total.
/// Needs several matrixWeeks docs at once (not the single live-subscribed
/// current week), so it fetches them one-shot via WorkspaceProvider.fetchMatrixWeek.
class _ActivityHeatmapCard extends StatefulWidget {
  final WorkspaceProvider workspace;
  const _ActivityHeatmapCard({super.key, required this.workspace});

  @override
  State<_ActivityHeatmapCard> createState() => _ActivityHeatmapCardState();
}

class _ActivityHeatmapCardState extends State<_ActivityHeatmapCard> {
  static const _weekSpan = 10;
  late final Future<List<MatrixWeekModel>> _weeksFuture = _loadWeeks();

  Future<List<MatrixWeekModel>> _loadWeeks() async {
    final anchor = widget.workspace.matrixWeekId;
    final weekIds = [for (var i = _weekSpan - 1; i >= 0; i--) shiftWeek(anchor, -i)];
    return Future.wait(weekIds.map(widget.workspace.fetchMatrixWeek));
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Activity Heatmap (Last 10 Weeks)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 20),
            FutureBuilder<List<MatrixWeekModel>>(
              future: _weeksFuture,
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                return _buildHeatmap(snapshot.data!);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeatmap(List<MatrixWeekModel> weeks) {
    var maxIntensity = 1;
    for (final week in weeks) {
      for (final day in kMatrixDays) {
        final intensity = week.dailyTotalPoints(day);
        if (intensity > maxIntensity) maxIntensity = intensity;
      }
    }

    final points = <ScatterSpot>[];
    for (var w = 0; w < weeks.length; w++) {
      for (var d = 0; d < kMatrixDays.length; d++) {
        final intensity = weeks[w].dailyTotalPoints(kMatrixDays[d]);
        final t = (intensity / maxIntensity).clamp(0.0, 1.0);
        points.add(ScatterSpot(
          w.toDouble(),
          (kMatrixDays.length - 1 - d).toDouble(),
          dotPainter: FlDotSquarePainter(
            size: 20,
            color: intensity == 0 ? AppColors.background : Color.lerp(const Color(0xFFDCFCE7), const Color(0xFF15803D), t)!,
            strokeColor: AppColors.border,
            strokeWidth: 1,
          ),
        ));
      }
    }

    return SizedBox(
      height: 220,
      child: ScatterChart(
        ScatterChartData(
          minX: -0.5,
          maxX: weeks.length - 0.5,
          minY: -0.5,
          maxY: kMatrixDays.length - 0.5,
          scatterSpots: points,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          scatterTouchData: ScatterTouchData(enabled: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 36,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final d = kMatrixDays.length - 1 - value.round();
                  if (d < 0 || d >= kMatrixDays.length) return const SizedBox.shrink();
                  return Text(kMatrixDays[d], style: const TextStyle(fontSize: 10, color: AppColors.textMuted));
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final w = value.round();
                  if (w < 0 || w >= weeks.length) return const SizedBox.shrink();
                  final label = weeks[w].weekId.split('-W').last;
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('W$label', style: const TextStyle(fontSize: 9, color: AppColors.textMuted)),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FinancialTargetsCard extends StatefulWidget {
  final bool canEdit;
  const _FinancialTargetsCard({required this.canEdit});

  @override
  State<_FinancialTargetsCard> createState() => _FinancialTargetsCardState();
}

class _FinancialTargetsCardState extends State<_FinancialTargetsCard> {
  final _targetController = TextEditingController();
  String? _syncedUid;

  @override
  void dispose() {
    _targetController.dispose();
    super.dispose();
  }

  Future<void> _saveTarget(WorkspaceProvider workspace) async {
    await runGuarded(
      context,
      () => workspace.saveDashboardSettings(
        workspace.settings.copyWith(targetFyc: double.tryParse(_targetController.text) ?? 0),
      ),
      successMessage: 'Target updated.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final workspace = context.watch<WorkspaceProvider>();
    if (workspace.currentUid != _syncedUid) {
      _syncedUid = workspace.currentUid;
      _targetController.text = workspace.settings.targetFyc.toStringAsFixed(0);
    }

    final actual = workspace.actualFyc;
    final target = workspace.settings.targetFyc;
    final diff = actual - target;
    final ratio = workspace.matrixWeek.closingRatioPercent;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Financial Targets', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 15,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: 220,
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _targetController,
                          enabled: widget.canEdit,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'MONTHLY FYC TARGET (RM)'),
                        ),
                      ),
                      if (widget.canEdit)
                        IconButton(
                          icon: const Icon(Icons.check, color: AppColors.successText),
                          onPressed: () => _saveTarget(workspace),
                          tooltip: 'Save target',
                        ),
                    ],
                  ),
                ),
                _readonlyStat('ACTUAL FYC ACHIEVED (RM)', actual.toStringAsFixed(2)),
                _readonlyStat('DIFFERENCE', 'RM ${diff.toStringAsFixed(2)}',
                    color: diff >= 0 ? AppColors.successText : AppColors.dangerText),
                _readonlyStat('WEEKLY CLOSING RATIO', '${ratio.toStringAsFixed(1)}%', color: AppColors.accent),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _readonlyStat(String label, String value, {Color? color}) {
    return SizedBox(
      width: 220,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(6)),
            child: Text(value, style: TextStyle(fontWeight: FontWeight.bold, color: color ?? AppColors.textMain)),
          ),
        ],
      ),
    );
  }
}

class _PoliciesCard extends StatefulWidget {
  final bool canEdit;
  const _PoliciesCard({required this.canEdit});

  @override
  State<_PoliciesCard> createState() => _PoliciesCardState();
}

class _PoliciesCardState extends State<_PoliciesCard> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _plan = TextEditingController();
  final _fyp = TextEditingController();
  final _ptpc = TextEditingController();
  final _fyc = TextEditingController();
  String _mode = 'Cash';
  DateTime? _date;

  @override
  void dispose() {
    _name.dispose();
    _plan.dispose();
    _fyp.dispose();
    _ptpc.dispose();
    _fyc.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _submit(WorkspaceProvider workspace) async {
    if (!_formKey.currentState!.validate() || _date == null) return;
    await runGuarded(
      context,
      () => workspace.addPolicy(PolicyModel(
        date: _date!,
        name: _name.text.trim(),
        plan: _plan.text.trim(),
        mode: _mode,
        fyp: double.tryParse(_fyp.text) ?? 0,
        ptpc: double.tryParse(_ptpc.text) ?? 0,
        fyc: double.tryParse(_fyc.text) ?? 0,
      )),
      successMessage: 'Policy added.',
    );
    _formKey.currentState!.reset();
    for (final c in [_name, _plan, _fyp, _ptpc, _fyc]) {
      c.clear();
    }
    setState(() => _date = null);
  }

  @override
  Widget build(BuildContext context) {
    final workspace = context.watch<WorkspaceProvider>();
    final policies = workspace.policies;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Monthly Policies Record', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                OutlinedButton.icon(
                  onPressed: () => showReportDialog(context, ReportService().policiesReport(policies)),
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: const Text('Report'),
                ),
              ],
            ),
            if (widget.canEdit) ...[
              const SizedBox(height: 15),
              Form(
                key: _formKey,
                child: Wrap(
                  spacing: 15,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    SizedBox(
                      width: 160,
                      child: InkWell(
                        onTap: _pickDate,
                        child: InputDecorator(
                          decoration: const InputDecoration(labelText: 'DATE'),
                          child: Text(_date == null
                              ? 'Select date'
                              : '${_date!.year}-${_date!.month.toString().padLeft(2, '0')}-${_date!.day.toString().padLeft(2, '0')}'),
                        ),
                      ),
                    ),
                    SizedBox(width: 180, child: TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'CLIENT NAME'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null)),
                    SizedBox(width: 160, child: TextFormField(controller: _plan, decoration: const InputDecoration(labelText: 'TYPE OF PLAN'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null)),
                    SizedBox(
                      width: 170,
                      child: DropdownButtonFormField<String>(
                        initialValue: _mode,
                        decoration: const InputDecoration(labelText: 'MODE'),
                        items: const [
                          DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                          DropdownMenuItem(value: 'Credit Card', child: Text('Credit Card')),
                          DropdownMenuItem(value: 'Online Transfer', child: Text('Online Transfer')),
                        ],
                        onChanged: (v) => setState(() => _mode = v!),
                      ),
                    ),
                    SizedBox(width: 130, child: TextFormField(controller: _fyp, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'FYP/TPC (RM)'), validator: (v) => (v == null || v.isEmpty) ? 'Required' : null)),
                    SizedBox(width: 130, child: TextFormField(controller: _ptpc, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'PTPC (RM)'), validator: (v) => (v == null || v.isEmpty) ? 'Required' : null)),
                    SizedBox(width: 130, child: TextFormField(controller: _fyc, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'FYC (RM)'), validator: (v) => (v == null || v.isEmpty) ? 'Required' : null)),
                    ElevatedButton(onPressed: () => _submit(workspace), child: const Text('Add Policy')),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 15),
            if (policies.isEmpty)
              const Text('No policies recorded yet.', style: TextStyle(color: AppColors.textMuted))
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                  columns: [
                    const DataColumn(label: Text('Date')),
                    const DataColumn(label: Text('Client')),
                    const DataColumn(label: Text('Plan')),
                    const DataColumn(label: Text('Mode')),
                    const DataColumn(label: Text('FYP/TPC')),
                    const DataColumn(label: Text('PTPC')),
                    const DataColumn(label: Text('FYC')),
                    if (widget.canEdit) const DataColumn(label: Text('')),
                  ],
                  rows: [
                    for (final p in policies)
                      DataRow(cells: [
                        DataCell(Text('${p.date.year}-${p.date.month.toString().padLeft(2, '0')}-${p.date.day.toString().padLeft(2, '0')}')),
                        DataCell(Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(p.plan)),
                        DataCell(Text(p.mode)),
                        DataCell(Text(p.fyp.toStringAsFixed(2))),
                        DataCell(Text(p.ptpc.toStringAsFixed(2))),
                        DataCell(Text(p.fyc.toStringAsFixed(2))),
                        if (widget.canEdit)
                          DataCell(IconButton(
                            icon: const Icon(Icons.delete_outline, color: AppColors.dangerText, size: 20),
                            onPressed: () => runGuarded(context, () => workspace.deletePolicy(p.id), successMessage: 'Policy removed.'),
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
