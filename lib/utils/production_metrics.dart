import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../constants/app_constants.dart';
import '../models/policy_model.dart';
import '../theme/app_theme.dart';

final _rmFormat = NumberFormat('#,##0');

/// Comma-grouped "RM 3,336,246" formatting used everywhere a production
/// figure is displayed on the Advisor Dashboard.
String formatRM(num value) => 'RM ${_rmFormat.format(value)}';

/// Sums the three MDRT-relevant totals out of the raw policy ledger —
/// mirrors WorkspaceProvider.actualFyc's fold-sum pattern, extended to
/// FYP/TPC so the Journey Status Bar can track all three at once.
class ProductionSnapshot {
  final double fyp;
  final double fyc;
  final double tpc;
  const ProductionSnapshot({required this.fyp, required this.fyc, required this.tpc});

  factory ProductionSnapshot.fromPolicies(List<PolicyModel> policies) {
    var fyp = 0.0, fyc = 0.0, tpc = 0.0;
    for (final p in policies) {
      fyp += p.fyp;
      fyc += p.fyc;
      tpc += p.ptpc;
    }
    return ProductionSnapshot(fyp: fyp, fyc: fyc, tpc: tpc);
  }
}

enum PaceStatus { ahead, onTrack, behind, critical }

extension PaceStatusX on PaceStatus {
  /// Loss-aversion color ramp: calm blue while on/ahead of pace, escalating
  /// through amber to crimson the further behind the prorated run-rate the
  /// advisor falls — this IS the "smart color theory" urgency signal from
  /// the dashboard spec, not just a status label.
  Color get color => switch (this) {
        PaceStatus.ahead => AppColors.successText,
        PaceStatus.onTrack => AppColors.accent,
        PaceStatus.behind => const Color(0xFFD97706), // amber
        PaceStatus.critical => AppColors.dangerText, // crimson
      };

  Color get background => switch (this) {
        PaceStatus.ahead => AppColors.successBg,
        PaceStatus.onTrack => const Color(0xFFEFF6FF),
        PaceStatus.behind => const Color(0xFFFEF3C7),
        PaceStatus.critical => AppColors.dangerBg,
      };

  /// Compact state-tag content — replaces the old full-width banner.
  String get badgeEmoji => switch (this) {
        PaceStatus.ahead => '🚀',
        PaceStatus.onTrack => '📈',
        PaceStatus.behind => '⚠️',
        PaceStatus.critical => '🚨',
      };

  String get badgeLabel => switch (this) {
        PaceStatus.ahead => 'Ahead of Pace',
        PaceStatus.onTrack => 'On Track',
        PaceStatus.behind => 'Off Track',
        PaceStatus.critical => 'Critical',
      };
}

/// Result of comparing one metric's actual-to-date value against the
/// day-prorated slice of its annual target.
class PaceResult {
  final double annualTarget;
  final double actual;
  final double expectedToDate;
  final double fractionOfYearElapsed;
  final PaceStatus status;
  const PaceResult({
    required this.annualTarget,
    required this.actual,
    required this.expectedToDate,
    required this.fractionOfYearElapsed,
    required this.status,
  });

  /// Positive = ahead of the prorated run-rate; negative = behind it.
  double get surplus => actual - expectedToDate;
  bool get isBehind => surplus < 0;
  double get progressFraction => annualTarget <= 0 ? 0 : (actual / annualTarget).clamp(0.0, 1.0);
}

/// Prorates [annualTarget] by how far calendar-year-[now.year] has elapsed
/// and compares it to [actual]. Ratio thresholds are deliberately generous
/// early in the year (a single slow week in January shouldn't read as
/// "critical") since the run-rate is still a coarse full-year proxy.
PaceResult calculatePace({required double annualTarget, required double actual, DateTime? now}) {
  final today = now ?? DateTime.now();
  final startOfYear = DateTime(today.year, 1, 1);
  final startOfNextYear = DateTime(today.year + 1, 1, 1);
  final totalDays = startOfNextYear.difference(startOfYear).inDays;
  final elapsedDays = today.difference(startOfYear).inDays + 1;
  final fraction = (elapsedDays / totalDays).clamp(0.0, 1.0);
  final expected = annualTarget * fraction;

  final ratio = expected <= 0 ? 1.0 : actual / expected;
  final status = ratio >= 1.0
      ? PaceStatus.ahead
      : ratio >= 0.9
          ? PaceStatus.onTrack
          : ratio >= 0.7
              ? PaceStatus.behind
              : PaceStatus.critical;

  return PaceResult(
    annualTarget: annualTarget,
    actual: actual,
    expectedToDate: expected,
    fractionOfYearElapsed: fraction,
    status: status,
  );
}

/// Loss-aversion framing per the dashboard spec: "RM 12,400 away from
/// dropping below MDRT pace" instead of a flat "Keep going" message.
String paceLossMessage(String metricLabel, PaceResult pace) {
  if (!pace.isBehind) return 'On pace for $metricLabel — keep the momentum.';
  return '${formatRM(pace.surplus.abs())} away from dropping below pace on $metricLabel.';
}

/// Same framing, anchored to a specific MDRT tier's commission threshold —
/// the headline urgency message for the Milestone Tracker.
String mdrtLossMessage(MdrtTier tier, PaceResult commissionPace) {
  if (!commissionPace.isBehind) {
    return 'On pace for ${tier.label} by year end — keep the momentum.';
  }
  return '${formatRM(commissionPace.surplus.abs())} away from dropping below ${tier.label} pace.';
}
