import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/prospect_model.dart';
import '../providers/session_provider.dart';
import '../providers/workspace_provider.dart';
import '../services/report_service.dart';
import '../theme/app_theme.dart';
import '../utils/prospect_scoring.dart';
import '../utils/ui_guard.dart';
import '../widgets/report_dialog.dart';

/// KPI-driven quick filters for the Prospect Registry list below — tapping
/// a KPI card applies it, tapping the active one again clears it.
enum ProspectFilter { all, favorite, highPotential, converted }

class Project100Screen extends StatefulWidget {
  const Project100Screen({super.key});

  @override
  State<Project100Screen> createState() => _Project100ScreenState();
}

class _Project100ScreenState extends State<Project100Screen> {
  ProspectFilter _filter = ProspectFilter.all;

  void _setFilter(ProspectFilter filter) {
    setState(() => _filter = _filter == filter ? ProspectFilter.all : filter);
  }

  @override
  Widget build(BuildContext context) {
    final prospects = context.watch<WorkspaceProvider>().prospects;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Project 100 (Prospects)',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          _KpiCardsRow(prospects: prospects, activeFilter: _filter, onFilterTap: _setFilter),
          const SizedBox(height: 20),
          _TopRecommendedProspects(prospects: prospects),
          const SizedBox(height: 20),
          _ProspectListCard(filter: _filter, onClearFilter: () => setState(() => _filter = ProspectFilter.all)),
        ],
      ),
    );
  }
}

/// Header KPI strip — Total / Favorite / High Potential / Converted, the
/// at-a-glance summary a sales CRM opens with. Each card doubles as a quick
/// filter for the registry list below.
class _KpiCardsRow extends StatelessWidget {
  final List<ProspectModel> prospects;
  final ProspectFilter activeFilter;
  final ValueChanged<ProspectFilter> onFilterTap;
  const _KpiCardsRow({required this.prospects, required this.activeFilter, required this.onFilterTap});

  @override
  Widget build(BuildContext context) {
    final total = prospects.length;
    final favorites = prospects.where((p) => p.favorite).length;
    final highPotential = prospects.where((p) => scoreProspect(p).conversionProbability >= 80).length;
    final converted = prospects.where((p) => p.isCustomer).length;

    final cards = [
      _KpiCard(
        icon: Icons.groups_outlined,
        label: 'Total Prospects',
        value: total,
        color: AppColors.accent,
        active: activeFilter == ProspectFilter.all,
        onTap: () => onFilterTap(ProspectFilter.all),
      ),
      _KpiCard(
        icon: Icons.star_rounded,
        label: 'Favorite Prospects',
        value: favorites,
        color: const Color(0xFF16A34A),
        active: activeFilter == ProspectFilter.favorite,
        onTap: () => onFilterTap(ProspectFilter.favorite),
      ),
      _KpiCard(
        icon: Icons.trending_up_rounded,
        label: 'High Potential',
        value: highPotential,
        color: const Color(0xFF2563EB),
        active: activeFilter == ProspectFilter.highPotential,
        onTap: () => onFilterTap(ProspectFilter.highPotential),
      ),
      _KpiCard(
        icon: Icons.verified_outlined,
        label: 'Converted',
        value: converted,
        color: AppColors.successText,
        active: activeFilter == ProspectFilter.converted,
        onTap: () => onFilterTap(ProspectFilter.converted),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;
        if (isWide) {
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
        return Wrap(
          spacing: 15,
          runSpacing: 15,
          children: [for (final c in cards) SizedBox(width: (constraints.maxWidth - 15) / 2, child: c)],
        );
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final int value;
  final Color color;
  final bool active;
  final VoidCallback onTap;
  const _KpiCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: active ? color.withValues(alpha: 0.07) : AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: active ? color : AppColors.border, width: active ? 1.6 : 1),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('$value', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.textMain)),
                    Text(label,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet instead of an always-on inline form, so the add-prospect
/// fields don't permanently clutter the registry screen — it's draggable
/// (DraggableScrollableSheet) so it can be collapsed toward the bottom edge.
/// Public (not a Project100Screen method) so AdvisorDashboardScreen's
/// Meeting Check-In "Add Prospect" shortcut can reuse the exact same form
/// without leaving the dashboard.
void openAddProspectSheet(BuildContext context) {
  final workspace = context.read<WorkspaceProvider>();
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.all(24),
          child: _ProspectForm(workspace: workspace),
        ),
      ),
    ),
  );
}

/// Top recommended-leads widget. Prefers open (not-yet-converted) prospects
/// ranked by Lead Score, but falls back to the full prospect list whenever
/// the open pool is empty (e.g. every prospect on file has already
/// converted) so the widget never shows "no recommendations" while real
/// prospect data exists in the registry below.
class _TopRecommendedProspects extends StatelessWidget {
  final List<ProspectModel> prospects;
  const _TopRecommendedProspects({required this.prospects});

  @override
  Widget build(BuildContext context) {
    final open = prospects.where((p) => !p.isCustomer).toList();
    final pool = open.isNotEmpty ? open : prospects;

    final ranked = pool.map((p) => (prospect: p, score: scoreProspect(p))).toList()
      ..sort((a, b) => b.score.total.compareTo(a.score.total));
    final top = ranked.take(3).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome, color: AppColors.accent, size: 18),
                const SizedBox(width: 8),
                Text('Top Recommended Prospects',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 14),
            if (prospects.isEmpty)
              const Text('Add your first prospect to see recommendations here.',
                  style: TextStyle(color: AppColors.textMuted))
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 760;
                  final tiles = [
                    for (final r in top) _RecommendedProspectTile(prospect: r.prospect, score: r.score),
                  ];
                  if (isWide) {
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < tiles.length; i++) ...[
                            if (i > 0) const SizedBox(width: 12),
                            Expanded(child: tiles[i]),
                          ],
                        ],
                      ),
                    );
                  }
                  return Column(children: [for (final t in tiles) ...[t, const SizedBox(height: 10)]]);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _RecommendedProspectTile extends StatelessWidget {
  final ProspectModel prospect;
  final ProspectScore score;
  const _RecommendedProspectTile({required this.prospect, required this.score});

  @override
  Widget build(BuildContext context) {
    final tier = score.tier;
    final probability = score.conversionProbability.round();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tier.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tier.color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${prospect.title} ${prospect.name}',
                    overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: tier.color, borderRadius: BorderRadius.circular(20)),
                child: Text('${score.total}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11.5)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text('Lead Score ${score.total}/$kMaxLeadScore',
                  style: TextStyle(color: tier.color, fontWeight: FontWeight.bold, fontSize: 11.5)),
              const SizedBox(width: 8),
              Text('· $probability% conversion', style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 6),
          Text(score.reasonSummary, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
        ],
      ),
    );
  }
}

class _ProspectForm extends StatefulWidget {
  final WorkspaceProvider workspace;
  const _ProspectForm({required this.workspace});

  @override
  State<_ProspectForm> createState() => _ProspectFormState();
}

class _ProspectFormState extends State<_ProspectForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _tel = TextEditingController();
  final _source = TextEditingController();
  final _occ = TextEditingController();
  final _income = TextEditingController();

  String _title = 'Mr.';
  String _code = '+60';
  String _age = '18-24';
  String _marital = 'Single';
  String _known = '< 1 Year';
  String _close = 'A - Very Close';
  String _potential = 'High';
  bool _submitting = false;

  @override
  void dispose() {
    _name.dispose();
    _tel.dispose();
    _source.dispose();
    _occ.dispose();
    _income.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    final success = await runGuarded(
      context,
      () => widget.workspace.addProspect(ProspectModel(
        title: _title,
        name: _name.text.trim(),
        code: _code,
        tel: _tel.text.trim(),
        source: _source.text.trim(),
        age: _age,
        marital: _marital,
        occ: _occ.text.trim(),
        income: num.tryParse(_income.text) ?? 0,
        known: _known,
        close: _close,
        potential: _potential,
      )),
      successMessage: 'Prospect added.',
    );
    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop();
    } else {
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.person_add_alt_1, color: AppColors.accent),
              SizedBox(width: 8),
              Text('Add New Prospect', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 15,
            runSpacing: 12,
            children: [
              _dropdown('Title', _title, const ['Mr.', 'Ms.', 'Mrs.', 'Dr.', 'Prof.'], (v) => setState(() => _title = v)),
              _field('Name', _name, required: true),
              _dropdown('Country Code', _code, const ['+60', '+65', '+1'], (v) => setState(() => _code = v)),
              _field('Telephone', _tel, required: true),
              _field('Source of Name', _source),
              _dropdown('Age Range', _age, const ['18-24', '25-35', '36-50', '51+'], (v) => setState(() => _age = v)),
              _dropdown('Marital Status', _marital, const ['Single', 'Married', 'Divorced'], (v) => setState(() => _marital = v)),
              _field('Occupation', _occ),
              _field('Annual Income (RM)', _income, keyboardType: TextInputType.number),
              _dropdown('How Long Known', _known, const ['< 1 Year', '1 - 3 Years', '3 - 5 Years', '> 5 Years'],
                  (v) => setState(() => _known = v)),
              _dropdown('Closeness', _close, const ['A - Very Close', 'B - Moderate', 'C - Acquaintance'],
                  (v) => setState(() => _close = v)),
              _dropdown('Potential', _potential, const ['High', 'Medium', 'Low'], (v) => setState(() => _potential = v)),
            ],
          ),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: ElevatedButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                    )
                  : const Text('Add Prospect'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(String label, TextEditingController controller, {bool required = false, TextInputType? keyboardType}) {
    return SizedBox(
      width: 220,
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(labelText: label.toUpperCase()),
        validator: required ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null : null,
      ),
    );
  }

  Widget _dropdown(String label, String value, List<String> options, ValueChanged<String> onChanged) {
    return SizedBox(
      width: 220,
      child: DropdownButtonFormField<String>(
        initialValue: value,
        decoration: InputDecoration(labelText: label.toUpperCase()),
        items: [for (final o in options) DropdownMenuItem(value: o, child: Text(o))],
        onChanged: (v) => onChanged(v!),
      ),
    );
  }
}

/// Card-row list (not a spreadsheet-style DataTable) so it never forces
/// horizontal scrolling on a laptop viewport: only the 6 essential columns
/// (Favorite, Name, Phone, Income, Potential, Stage) render inline; the
/// rest live behind each row's expand toggle. Report + Add New Prospect
/// live in this card's header, far right, HubSpot/Salesforce-registry style.
class _ProspectListCard extends StatefulWidget {
  final ProspectFilter filter;
  final VoidCallback onClearFilter;
  const _ProspectListCard({required this.filter, required this.onClearFilter});

  @override
  State<_ProspectListCard> createState() => _ProspectListCardState();
}

class _ProspectListCardState extends State<_ProspectListCard> {
  final _searchController = TextEditingController();
  String _query = '';
  final Set<String> _expandedIds = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesFilter(ProspectModel p) {
    switch (widget.filter) {
      case ProspectFilter.all:
        return true;
      case ProspectFilter.favorite:
        return p.favorite;
      case ProspectFilter.highPotential:
        return scoreProspect(p).conversionProbability >= 80;
      case ProspectFilter.converted:
        return p.isCustomer;
    }
  }

  String get _filterLabel => switch (widget.filter) {
        ProspectFilter.all => '',
        ProspectFilter.favorite => 'Favorite',
        ProspectFilter.highPotential => 'High Potential (≥80% conversion)',
        ProspectFilter.converted => 'Converted',
      };

  @override
  Widget build(BuildContext context) {
    final workspace = context.watch<WorkspaceProvider>();
    final session = context.watch<SessionProvider>();
    final canEdit = session.canEdit(FieldScope.generalData);
    final allProspects = workspace.prospects;

    final query = _query.trim().toLowerCase();
    final prospects = allProspects.where(_matchesFilter).where((p) {
      if (query.isEmpty) return true;
      return p.name.toLowerCase().contains(query) || '${p.code}${p.tel}'.contains(query);
    }).toList();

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
              runSpacing: 12,
              children: [
                const Text('Prospect Registry', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => showReportDialog(context, ReportService().prospectsReport(allProspects)),
                      icon: const Icon(Icons.description_outlined, size: 18),
                      label: const Text('Report'),
                    ),
                    if (canEdit) ...[
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        onPressed: () => openAddProspectSheet(context),
                        icon: const Icon(Icons.add),
                        label: const Text('Add New Prospect'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            const SizedBox(height: 15),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 360,
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search by name or phone…',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () => setState(() {
                                _searchController.clear();
                                _query = '';
                              }),
                            ),
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                if (widget.filter != ProspectFilter.all)
                  Chip(
                    label: Text('Filter: $_filterLabel'),
                    onDeleted: widget.onClearFilter,
                    deleteIcon: const Icon(Icons.close, size: 16),
                    backgroundColor: AppColors.accent.withValues(alpha: 0.1),
                    labelStyle: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w600, fontSize: 12),
                  ),
              ],
            ),
            const SizedBox(height: 15),
            if (allProspects.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text('No prospects added yet.', style: TextStyle(color: AppColors.textMuted)),
              )
            else if (prospects.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text('No prospects match your search or filter.', style: TextStyle(color: AppColors.textMuted)),
              )
            else ...[
              const _ProspectRowHeader(),
              for (final p in prospects)
                _ProspectRow(
                  key: ValueKey(p.id),
                  prospect: p,
                  canEdit: canEdit,
                  expanded: _expandedIds.contains(p.id),
                  onToggleExpand: () => setState(() {
                    if (!_expandedIds.add(p.id)) _expandedIds.remove(p.id);
                  }),
                  onToggleFavorite: () => workspace.setProspectFavorite(p.id, !p.favorite),
                  onAdvanceStage: () => workspace.advanceProspectStage(p.id),
                  onDelete: () => runGuarded(
                    context,
                    () => workspace.deleteProspect(p.id),
                    successMessage: 'Prospect removed.',
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Column header row — widths mirror _ProspectRow's layout exactly.
class _ProspectRowHeader extends StatelessWidget {
  const _ProspectRowHeader();

  static const _headerStyle = TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textMuted);

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          SizedBox(width: 36),
          Expanded(flex: 3, child: Text('NAME', style: _headerStyle)),
          SizedBox(width: 110, child: Text('PHONE', style: _headerStyle)),
          SizedBox(width: 95, child: Text('INCOME', style: _headerStyle)),
          SizedBox(width: 130, child: Text('POTENTIAL', style: _headerStyle)),
          SizedBox(width: 128, child: Text('STAGE', style: _headerStyle)),
          SizedBox(width: 36),
        ],
      ),
    );
  }
}

class _ProspectRow extends StatelessWidget {
  final ProspectModel prospect;
  final bool canEdit;
  final bool expanded;
  final VoidCallback onToggleExpand;
  final VoidCallback onToggleFavorite;
  final VoidCallback onAdvanceStage;
  final VoidCallback onDelete;

  const _ProspectRow({
    super.key,
    required this.prospect,
    required this.canEdit,
    required this.expanded,
    required this.onToggleExpand,
    required this.onToggleFavorite,
    required this.onAdvanceStage,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final score = scoreProspect(prospect);
    // Green = favorite takes priority over the tier badge's own (subtler)
    // background, per spec: favorite is the primary highlight signal.
    final rowColor = prospect.favorite ? const Color(0xFFECFDF5) : Colors.transparent;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: rowColor,
        borderRadius: BorderRadius.circular(10),
        border: prospect.favorite ? Border.all(color: const Color(0xFF86EFAC)) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onToggleExpand,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 36,
                    child: IconButton(
                      icon: Icon(
                        prospect.favorite ? Icons.star_rounded : Icons.star_border_rounded,
                        color: prospect.favorite ? const Color(0xFFF59E0B) : AppColors.textMuted,
                      ),
                      tooltip: prospect.favorite ? 'Unfavorite' : 'Mark as favorite',
                      onPressed: canEdit ? onToggleFavorite : null,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text('${prospect.title} ${prospect.name}',
                        overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  SizedBox(
                    width: 110,
                    child: Text('${prospect.code}${prospect.tel}',
                        overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
                  ),
                  SizedBox(width: 95, child: Text('RM ${prospect.income}', style: const TextStyle(fontSize: 12.5))),
                  SizedBox(width: 130, child: _TierBadge(tier: score.tier)),
                  SizedBox(
                    width: 128,
                    child: _StageChip(stage: prospect.stage, onAdvance: canEdit ? onAdvanceStage : null),
                  ),
                  SizedBox(
                    width: 36,
                    child: Icon(expanded ? Icons.expand_less : Icons.expand_more, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(46, 0, 12, 12),
              child: Wrap(
                spacing: 24,
                runSpacing: 8,
                children: [
                  _detail('Source', prospect.source.isEmpty ? '—' : prospect.source),
                  _detail('Age Range', prospect.age),
                  _detail('Marital Status', prospect.marital),
                  _detail('Occupation', prospect.occ.isEmpty ? '—' : prospect.occ),
                  _detail('Known', prospect.known),
                  _detail('Closeness', prospect.close),
                  _detail('Lead Score', '${score.total}/$kMaxLeadScore  ·  ${score.conversionProbability.round()}% conversion'),
                  _detail('Score Breakdown', score.reasonSummary),
                  if (canEdit)
                    TextButton.icon(
                      onPressed: onDelete,
                      icon: const Icon(Icons.delete_outline, color: AppColors.dangerText, size: 18),
                      label: const Text('Delete', style: TextStyle(color: AppColors.dangerText)),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _detail(String label, String value) {
    return SizedBox(
      width: 220,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.textMuted)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 12.5)),
        ],
      ),
    );
  }
}

/// Blue = High Potential (and Hot Lead, more urgently colored) · Gray =
/// Medium/Low — replaces the old blanket yellow row highlight with a
/// per-prospect badge instead.
class _TierBadge extends StatelessWidget {
  final ProspectTier tier;
  const _TierBadge({required this.tier});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: tier.background, borderRadius: BorderRadius.circular(20)),
      child: Text(tier.label,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: tier.color)),
    );
  }
}

/// The CRM stage funnel badge — New Lead -> Contacted -> Qualified ->
/// Proposal Sent -> Converted. Tapping it *is* the "Convert" action: it
/// advances the prospect one stage forward. Sits on every registry row, not
/// tucked behind the expand panel, so the funnel action is always reachable.
class _StageChip extends StatelessWidget {
  final String stage;
  final VoidCallback? onAdvance;
  const _StageChip({required this.stage, required this.onAdvance});

  static const _stageColors = {
    'New Lead': Color(0xFF64748B),
    'Contacted': Color(0xFF2563EB),
    'Qualified': Color(0xFF7C3AED),
    'Proposal Sent': Color(0xFFD97706),
    'Converted': Color(0xFF16A34A),
  };

  @override
  Widget build(BuildContext context) {
    final color = _stageColors[stage] ?? AppColors.textMuted;
    final isConverted = stage == ProspectModel.kConverted;
    final nextIdx = ProspectModel.stages.indexOf(stage) + 1;
    final nextLabel = nextIdx < ProspectModel.stages.length ? ProspectModel.stages[nextIdx] : null;

    return Tooltip(
      message: isConverted ? 'Converted' : (nextLabel == null ? stage : 'Advance to $nextLabel'),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isConverted ? null : onAdvance,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color.withValues(alpha: 0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(stage,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: color)),
                ),
                if (!isConverted && onAdvance != null) ...[
                  const SizedBox(width: 3),
                  Icon(Icons.arrow_forward_rounded, size: 11, color: color),
                ] else if (isConverted) ...[
                  const SizedBox(width: 3),
                  Icon(Icons.check_circle, size: 11, color: color),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
