import 'package:flutter/material.dart';

import '../models/prospect_model.dart';
import '../theme/app_theme.dart';

/// Lead-scoring tiers derived from [ProspectScore.conversionProbability]
/// (0-100), not the raw point total — keeps the same 90/70/50 breakpoints
/// meaningful regardless of how the underlying point weights change.
enum ProspectTier { hot, high, medium, low }

extension ProspectTierX on ProspectTier {
  String get label => switch (this) {
        ProspectTier.hot => 'Hot Lead',
        ProspectTier.high => 'High Potential',
        ProspectTier.medium => 'Medium',
        ProspectTier.low => 'Low',
      };

  Color get color => switch (this) {
        ProspectTier.hot => const Color(0xFFDC2626), // red — most urgent
        ProspectTier.high => AppColors.accent, // blue, per spec
        ProspectTier.medium => const Color(0xFF64748B), // slate/gray
        ProspectTier.low => const Color(0xFF94A3B8), // muted gray
      };

  Color get background => switch (this) {
        ProspectTier.hot => const Color(0xFFFEE2E2),
        ProspectTier.high => const Color(0xFFEFF6FF),
        ProspectTier.medium => const Color(0xFFF1F5F9),
        ProspectTier.low => const Color(0xFFF8FAFC),
      };
}

/// One contributing factor behind a prospect's score — powers both the
/// score itself and the human-readable "reason" shown on the Top
/// Recommended Prospects widget.
class ScoreFactor {
  final String reason;
  final int points;
  const ScoreFactor(this.reason, this.points);
}

/// Max attainable Lead Score — sum of each factor's top weight
/// (35 income + 25 age + 15 marital + 25 closeness + 20 known duration).
const int kMaxLeadScore = 120;

class ProspectScore {
  final int total; // Lead Score, out of kMaxLeadScore
  final List<ScoreFactor> factors;
  const ProspectScore({required this.total, required this.factors});

  /// Conversion Probability = (Lead Score / Max Score) x 100.
  double get conversionProbability => (total / kMaxLeadScore) * 100;

  ProspectTier get tier {
    final p = conversionProbability;
    if (p >= 90) return ProspectTier.hot;
    if (p >= 70) return ProspectTier.high;
    if (p >= 50) return ProspectTier.medium;
    return ProspectTier.low;
  }

  /// Short human-readable summary of why this prospect scored well, e.g.
  /// "High income, married, very close relationship" — used by the Top
  /// Recommended Prospects widget.
  String get reasonSummary =>
      factors.isEmpty ? 'Limited profile data on file' : factors.map((f) => f.reason).join(', ');
}

int _incomeScore(num income) {
  if (income >= 10000) return 35;
  if (income >= 6000) return 25;
  if (income >= 3000) return 15;
  return 5;
}

String _incomeReason(num income) {
  if (income >= 10000) return 'High income';
  if (income >= 6000) return 'Strong income';
  if (income >= 3000) return 'Moderate income';
  return 'Entry-level income';
}

// Age dropdown offers '18-24' / '25-35' / '36-50' / '51+' (matching the
// scoring spec's bands exactly); legacy labels ('18-25', '26-35', '36-45',
// '46+') are mapped alongside them so previously-saved prospects still
// score correctly without a data migration.
int _ageScore(String age) {
  switch (age) {
    case '18-24':
    case '18-25':
      return 5;
    case '25-35':
    case '26-35':
      return 20;
    case '36-50':
    case '36-45':
      return 25;
    case '51+':
    case '46+':
      return 10;
    default:
      return 5;
  }
}

String _ageReason(String age) {
  switch (age) {
    case '18-24':
    case '18-25':
      return 'Early-career age';
    case '25-35':
    case '26-35':
      return 'Prime age range';
    case '36-50':
    case '36-45':
      return 'Peak earning age';
    default:
      return 'Mature age range';
  }
}

int _maritalScore(String marital) => marital == 'Married' ? 15 : 5;

// Closeness dropdown is free-text-prefixed ('A - Very Close', 'B - Moderate',
// 'C - Acquaintance'); 'D' isn't currently offered as a form option but is
// scored for completeness per the spec's 4-tier model.
int _closenessScore(String close) {
  if (close.startsWith('A')) return 25;
  if (close.startsWith('B')) return 15;
  if (close.startsWith('C')) return 10;
  return 5;
}

String _closenessReason(String close) {
  if (close.startsWith('A')) return 'Very close relationship';
  if (close.startsWith('B')) return 'Moderately close relationship';
  if (close.startsWith('C')) return 'Acquaintance-level relationship';
  return 'Distant relationship';
}

int _knownScore(String known) {
  if (known == '< 1 Year') return 5;
  if (known == '1 - 3 Years') return 15;
  return 20; // '3 - 5 Years' / '> 5 Years' both fall under the "3+ years" band
}

String _knownReason(String known) {
  if (known == '< 1 Year') return 'Known less than a year';
  if (known == '1 - 3 Years') return 'Known 1-3 years';
  return 'Known 3+ years';
}

/// Scores one prospect against the numeric lead-scoring model:
///   Income:    <3000=5 · 3000-5999=15 · 6000-9999=25 · 10000+=35
///   Age:       18-24=5 · 25-35=20 · 36-50=25 · 51+=10
///   Marital:   Single=5 · Married=15
///   Closeness: A=25 · B=15 · C=10 · D=5
///   Known:     <1yr=5 · 1-3yrs=15 · 3+yrs=20
/// Lead Score = sum of the above (max [kMaxLeadScore]). Conversion
/// Probability is exposed via [ProspectScore.conversionProbability].
ProspectScore scoreProspect(ProspectModel p) {
  final factors = <ScoreFactor>[
    ScoreFactor(_incomeReason(p.income), _incomeScore(p.income)),
    ScoreFactor(_ageReason(p.age), _ageScore(p.age)),
    ScoreFactor(p.marital == 'Married' ? 'Married' : (p.marital.isEmpty ? 'Single' : p.marital), _maritalScore(p.marital)),
    ScoreFactor(_closenessReason(p.close), _closenessScore(p.close)),
    ScoreFactor(_knownReason(p.known), _knownScore(p.known)),
  ];

  final total = factors.fold<int>(0, (sum, f) => sum + f.points);
  return ProspectScore(total: total, factors: factors);
}
