import 'package:intl/intl.dart';

import '../constants/app_constants.dart';
import '../models/follow_up_model.dart';
import '../models/matrix_model.dart';
import '../models/planner_model.dart';
import '../models/policy_model.dart';
import '../models/prospect_model.dart';
import '../models/report_data.dart';
import '../utils/week_utils.dart';

final _dateFmt = DateFormat('d MMM yyyy');

/// Pure/testable construction of report content — no Firestore, no dart:html.
/// Mirrors the 5 branches of triggerReport() in the original index.html.
class ReportService {
  ReportData prospectsReport(List<ProspectModel> prospects) {
    final highCount = prospects.where((p) => p.isHighPotential).length;
    return ReportData(
      title: 'Project 100 Summary Report',
      summaryLines: [
        'Total Registered Leads: ${prospects.length}',
        'High Potential Leads (Highlighted): $highCount',
      ],
      columns: const ['Name', 'Phone', 'Occupation', 'Potential'],
      rows: [
        for (final p in prospects) ['${p.title} ${p.name}', '${p.code}${p.tel}', p.occ, p.potential],
      ],
    );
  }

  ReportData plannerReport({required String weekId, required String day, required PlannerWeekModel week}) {
    final slots = week.days[day] ?? const [];
    final scheduled = slots.where((s) => !s.isEmpty).toList();
    return ReportData(
      title: 'Daily Schedule Report - $day',
      summaryLines: ['Week: $weekId ${weekRangeLabel(weekId)}', 'Day: $day'],
      columns: const ['Time', 'Activity', 'Remarks'],
      rows: [
        for (final s in scheduled) [s.hour, s.activityLabel, s.remarks.isEmpty ? 'No notes' : s.remarks],
      ],
    );
  }

  ReportData matrixReport(MatrixWeekModel matrix) {
    return ReportData(
      title: 'Weekly Points Collection Tally',
      summaryLines: ['Total Weekly Accumulated Effort: ${matrix.weeklyTotalPoints} points'],
      columns: const ['Activity Type', 'Total Score Weight'],
      rows: [
        for (final act in kActivitiesList) [act.name, '${matrix.activityTotalPoints(act.id)}'],
      ],
    );
  }

  ReportData followUpsReport(List<FollowUpModel> followUps) {
    return ReportData(
      title: 'Pending Client Follow-up Matrix',
      columns: const ['Client Name', 'Due Date', 'Particulars'],
      rows: [
        for (final f in followUps) [f.client, _dateFmt.format(f.date), f.particular],
      ],
    );
  }

  ReportData policiesReport(List<PolicyModel> policies) {
    return ReportData(
      title: 'Monthly Policies Record',
      columns: const ['Date', 'Client Name', 'Plan', 'Mode', 'FYP/TPC', 'PTPC', 'FYC'],
      rows: [
        for (final p in policies)
          [
            _dateFmt.format(p.date),
            p.name,
            p.plan,
            p.mode,
            p.fyp.toStringAsFixed(2),
            p.ptpc.toStringAsFixed(2),
            p.fyc.toStringAsFixed(2),
          ],
      ],
    );
  }
}
