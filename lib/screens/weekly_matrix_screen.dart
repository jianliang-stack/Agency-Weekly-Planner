import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../constants/app_constants.dart';
import '../models/follow_up_model.dart';
import '../models/matrix_model.dart';
import '../models/user_role.dart';
import '../providers/session_provider.dart';
import '../providers/workspace_provider.dart';
import '../services/report_service.dart';
import '../theme/app_theme.dart';
import '../utils/ui_guard.dart';
import '../widgets/report_dialog.dart';
import '../widgets/workspace_gate.dart';

class WeeklyMatrixScreen extends StatefulWidget {
  const WeeklyMatrixScreen({super.key});

  @override
  State<WeeklyMatrixScreen> createState() => _WeeklyMatrixScreenState();
}

class _WeeklyMatrixScreenState extends State<WeeklyMatrixScreen> {
  String? _syncedUid;
  Map<String, Map<String, int>> _entries = {};
  final Map<String, TextEditingController> _cellControllers = {};
  bool _countsDirty = false;

  final _notesController = TextEditingController();
  bool _notesDirty = false;

  final _bybController = TextEditingController();
  final _trainingController = TextEditingController();

  void _syncFromWorkspace(WorkspaceProvider workspace) {
    _entries = {
      for (final act in kActivitiesList) act.id: Map<String, int>.from(workspace.matrixWeek.entries[act.id] ?? {}),
    };
    for (final act in kActivitiesList) {
      for (final day in kMatrixDays) {
        _controllerFor(act.id, day).text = '${_entries[act.id]?[day] ?? 0}';
      }
    }
    if (!_notesDirty) _notesController.text = workspace.matrixWeek.leaderNotes;
    _bybController.text = '${workspace.settings.recBYB}';
    _trainingController.text = '${workspace.settings.recTraining}';
    _countsDirty = false;
  }

  TextEditingController _controllerFor(String activityId, String day) {
    return _cellControllers.putIfAbsent('${activityId}_$day', () => TextEditingController());
  }

  @override
  void dispose() {
    for (final c in _cellControllers.values) {
      c.dispose();
    }
    _notesController.dispose();
    _bybController.dispose();
    _trainingController.dispose();
    super.dispose();
  }

  MatrixWeekModel get _liveMatrix =>
      MatrixWeekModel(weekId: '', entries: _entries, leaderNotes: _notesController.text);

  Future<void> _saveMatrix(WorkspaceProvider workspace) async {
    await runGuarded(
      context,
      () async {
        await workspace.saveMatrixEntries(_entries);
        await workspace.saveDashboardSettings(workspace.settings.copyWith(
          recBYB: int.tryParse(_bybController.text) ?? 0,
          recTraining: int.tryParse(_trainingController.text) ?? 0,
        ));
      },
      successMessage: 'Matrix saved.',
    );
    setState(() => _countsDirty = false);
  }

  Future<void> _saveNotes(WorkspaceProvider workspace) async {
    await runGuarded(context, () => workspace.saveLeaderNotes(_notesController.text), successMessage: 'Note saved.');
    setState(() => _notesDirty = false);
  }

  @override
  Widget build(BuildContext context) {
    final workspace = context.watch<WorkspaceProvider>();
    final session = context.watch<SessionProvider>();
    final canEditCounts = session.canEdit(FieldScope.generalData);
    final canEditNotes = session.canEdit(FieldScope.leaderNotes);
    final canViewMatrixReport = session.role != null && !session.role!.isAdvisor;

    if (workspace.currentUid != _syncedUid) {
      // Switching which user's workspace is in view (e.g. a manager changing
      // the TEAM VIEW dropdown) always resyncs, even over unsaved local
      // edits — those edits belonged to the previous user's context.
      _syncedUid = workspace.currentUid;
      _notesDirty = false;
      _syncFromWorkspace(workspace);
    } else if (!_countsDirty) {
      // Same user still in view: only pull in server updates (e.g. the
      // initial async load resolving) when there's nothing unsaved to protect.
      _syncFromWorkspace(workspace);
    }

    final matrix = _liveMatrix;

    return WorkspaceGate(
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.all(30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Weekly Points Collection & Matrix',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            _buildActivityTable(matrix, canEditCounts, canViewMatrixReport, workspace),
            const SizedBox(height: 25),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _buildRecruitingCard(canEditCounts)),
                  const SizedBox(width: 15),
                  Expanded(child: _buildGrowthCard(matrix)),
                ],
              ),
            ),
            const SizedBox(height: 25),
            _FollowUpCard(canEdit: canEditCounts),
            const SizedBox(height: 25),
            _buildLeaderNotesCard(canEditNotes, workspace),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityTable(
      MatrixWeekModel matrix, bool canEditCounts, bool canViewReport, WorkspaceProvider workspace) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Activity Tracker (Input times conducted)',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Row(
                  children: [
                    if (canEditCounts)
                      ElevatedButton.icon(
                        onPressed: () => _saveMatrix(workspace),
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: const Text('Save'),
                      ),
                    if (canViewReport) ...[
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: () => showReportDialog(context, ReportService().matrixReport(matrix)),
                        icon: const Icon(Icons.description_outlined, size: 18),
                        label: const Text('Report'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            const SizedBox(height: 15),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                columns: [
                  const DataColumn(label: Text('Activity')),
                  const DataColumn(label: Text('Pts')),
                  for (final day in kMatrixDays) DataColumn(label: Text(day)),
                  const DataColumn(label: Text('Total')),
                ],
                rows: [
                  for (final act in kActivitiesList)
                    DataRow(cells: [
                      DataCell(Text(act.name)),
                      DataCell(Text('${act.pts}')),
                      for (final day in kMatrixDays)
                        DataCell(SizedBox(
                          width: 46,
                          child: TextField(
                            controller: _controllerFor(act.id, day),
                            enabled: canEditCounts,
                            textAlign: TextAlign.center,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(isDense: true),
                            onChanged: (v) => setState(() {
                              _entries[act.id]![day] = int.tryParse(v) ?? 0;
                              _countsDirty = true;
                            }),
                          ),
                        )),
                      DataCell(Text('${matrix.activityTotalPoints(act.id)}',
                          style: const TextStyle(fontWeight: FontWeight.bold))),
                    ]),
                ],
              ),
            ),
            const Divider(height: 30),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final day in kMatrixDays)
                  _DayTotalBadge(day: day, points: matrix.dailyTotalPoints(day)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(20)),
                  child: Text('Week Total: ${matrix.weeklyTotalPoints}',
                      style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecruitingCard(bool canEdit) {
    final byb = int.tryParse(_bybController.text) ?? 0;
    final training = int.tryParse(_trainingController.text) ?? 0;
    final hasData = byb > 0 || training > 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Weekly Recruiting Activity', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _bybController,
                    enabled: canEdit,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'JOIN BYB (PPL)'),
                    onChanged: (_) => setState(() => _countsDirty = true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _trainingController,
                    enabled: canEdit,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'JOIN TRAINING (PPL)'),
                    onChanged: (_) => setState(() => _countsDirty = true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 130,
              child: PieChart(
                PieChartData(
                  centerSpaceRadius: 30,
                  sectionsSpace: 2,
                  sections: hasData
                      ? [
                          PieChartSectionData(value: byb.toDouble(), color: AppColors.accent, title: '$byb', radius: 40),
                          PieChartSectionData(
                              value: training.toDouble(), color: const Color(0xFF10B981), title: '$training', radius: 40),
                        ]
                      : [PieChartSectionData(value: 1, color: AppColors.border, title: '', radius: 40)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGrowthCard(MatrixWeekModel matrix) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Weekly Growth Dashboard', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(child: _statTile('Presentations', '${matrix.totalPresentations}')),
                const SizedBox(width: 12),
                Expanded(child: _statTile('Cases Closed', '${matrix.totalCasesClosed}')),
              ],
            ),
            const SizedBox(height: 12),
            _statTile('Success Ratio (Closed / Presentation)', '${matrix.closingRatioPercent.toStringAsFixed(1)}%',
                accent: true),
          ],
        ),
      ),
    );
  }

  Widget _statTile(String label, String value, {bool accent = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(color: const Color(0xFFF8FAFC), border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
      child: Column(
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted), textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(value,
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.bold, color: accent ? AppColors.accent : AppColors.primary)),
        ],
      ),
    );
  }

  Widget _buildLeaderNotesCard(bool canEdit, WorkspaceProvider workspace) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Leader Comment', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              enabled: canEdit,
              maxLines: 4,
              decoration: const InputDecoration(hintText: 'Manager comments go here...'),
              onChanged: (_) => setState(() => _notesDirty = true),
            ),
            if (canEdit) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(onPressed: () => _saveNotes(workspace), child: const Text('Save Note')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DayTotalBadge extends StatelessWidget {
  final String day;
  final int points;
  const _DayTotalBadge({required this.day, required this.points});

  @override
  Widget build(BuildContext context) {
    final good = points >= kDailyPointsGoal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: good ? AppColors.successBg : AppColors.dangerBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text('$day: $points',
          style: TextStyle(
              color: good ? AppColors.successText : AppColors.dangerText, fontWeight: FontWeight.bold, fontSize: 12)),
    );
  }
}

class _FollowUpCard extends StatefulWidget {
  final bool canEdit;
  const _FollowUpCard({required this.canEdit});

  @override
  State<_FollowUpCard> createState() => _FollowUpCardState();
}

class _FollowUpCardState extends State<_FollowUpCard> {
  final _formKey = GlobalKey<FormState>();
  final _client = TextEditingController();
  final _particular = TextEditingController();
  DateTime? _date;

  @override
  void dispose() {
    _client.dispose();
    _particular.dispose();
    super.dispose();
  }

  Future<void> _submit(WorkspaceProvider workspace) async {
    if (!_formKey.currentState!.validate() || _date == null) return;
    await runGuarded(
      context,
      () => workspace.addFollowUp(FollowUpModel(client: _client.text.trim(), date: _date!, particular: _particular.text.trim())),
      successMessage: 'Follow up added.',
    );
    _formKey.currentState!.reset();
    _client.clear();
    _particular.clear();
    setState(() => _date = null);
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

  @override
  Widget build(BuildContext context) {
    final workspace = context.watch<WorkspaceProvider>();
    final followUps = workspace.followUps;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Follow Up Particular List', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                OutlinedButton.icon(
                  onPressed: () => showReportDialog(context, ReportService().followUpsReport(followUps)),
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
                      width: 220,
                      child: TextFormField(
                        controller: _client,
                        decoration: const InputDecoration(labelText: 'CLIENT NAME'),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                      ),
                    ),
                    SizedBox(
                      width: 180,
                      child: InkWell(
                        onTap: _pickDate,
                        child: InputDecorator(
                          decoration: const InputDecoration(labelText: 'DATE'),
                          child: Text(_date == null ? 'Select date' : '${_date!.year}-${_date!.month.toString().padLeft(2, '0')}-${_date!.day.toString().padLeft(2, '0')}'),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 260,
                      child: TextFormField(
                        controller: _particular,
                        decoration: const InputDecoration(labelText: 'PARTICULAR / REMARKS'),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                      ),
                    ),
                    ElevatedButton(onPressed: () => _submit(workspace), child: const Text('Add Follow Up')),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 15),
            if (followUps.isEmpty)
              const Text('No follow ups yet.', style: TextStyle(color: AppColors.textMuted))
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                  columns: [
                    const DataColumn(label: Text('No.')),
                    const DataColumn(label: Text('Client')),
                    const DataColumn(label: Text('Date')),
                    const DataColumn(label: Text('Particulars')),
                    if (widget.canEdit) const DataColumn(label: Text('')),
                  ],
                  rows: [
                    for (var i = 0; i < followUps.length; i++)
                      DataRow(cells: [
                        DataCell(Text('${i + 1}')),
                        DataCell(Text(followUps[i].client)),
                        DataCell(Text(
                            '${followUps[i].date.year}-${followUps[i].date.month.toString().padLeft(2, '0')}-${followUps[i].date.day.toString().padLeft(2, '0')}')),
                        DataCell(Text(followUps[i].particular)),
                        if (widget.canEdit)
                          DataCell(IconButton(
                            icon: const Icon(Icons.delete_outline, color: AppColors.dangerText, size: 20),
                            onPressed: () => runGuarded(context, () => workspace.deleteFollowUp(followUps[i].id),
                                successMessage: 'Follow up removed.'),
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
