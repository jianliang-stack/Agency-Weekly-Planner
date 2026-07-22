/// Static reference data ported verbatim from the original index.html.
/// These are fixed business rules (point values, hour slots, activity codes),
/// not user data, so they stay as Dart constants rather than Firestore documents.
library;

class ActivityDef {
  final String id;
  final String name;
  final int pts;
  const ActivityDef({required this.id, required this.name, required this.pts});
}

/// Weekly Points Collection & Matrix activity list (Module 3).
const List<ActivityDef> kActivitiesList = [
  ActivityDef(id: 'make_apt', name: 'Making Appointment', pts: 0),
  ActivityDef(id: 'apt', name: 'Appointment', pts: 1),
  ActivityDef(id: 'approach', name: 'Approach', pts: 2),
  ActivityDef(id: 'pres', name: 'Presentation', pts: 3),
  ActivityDef(id: 'follow', name: 'Follow Up', pts: 0),
  ActivityDef(id: 'close', name: 'Case Closed', pts: 4),
  ActivityDef(id: 'ref', name: 'Referral', pts: 2),
  ActivityDef(id: 'serv', name: 'Service', pts: 1),
  ActivityDef(id: 'reg_con', name: 'Regular Contact', pts: 0),
  ActivityDef(id: 'rec_app', name: 'Recruiting Approach', pts: 0),
];

/// Matrix covers all 7 days; the Daily Schedule Planner UI only exposes Mon-Fri tabs,
/// but the data model supports all 7 (kept consistent with the original key scheme).
const List<String> kMatrixDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const List<String> kPlannerDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];

const List<String> kPlannerHours = [
  '08:00 AM', '09:00 AM', '10:00 AM', '11:00 AM', '12:00 PM',
  '01:00 PM', '02:00 PM', '03:00 PM', '04:00 PM', '05:00 PM', '06:00 PM',
  '07:00 PM', '08:00 PM', '09:00 PM', '10:00 PM', '11:00 PM', '12:00 AM',
];

class PlannerActivityDef {
  final String code;
  final String label;
  const PlannerActivityDef({required this.code, required this.label});
}

/// Daily Schedule Planner activity codes (Module 2).
const List<PlannerActivityDef> kPlannerActivities = [
  PlannerActivityDef(code: '', label: 'Select Activity...'),
  PlannerActivityDef(code: 'A', label: 'A - Approach'),
  PlannerActivityDef(code: 'P', label: 'P - Presentation'),
  PlannerActivityDef(code: 'F', label: 'F - Follow Up'),
  PlannerActivityDef(code: 'C', label: 'C - Close File'),
  PlannerActivityDef(code: 'R', label: 'R - Referral'),
  PlannerActivityDef(code: 'S', label: 'S - Service'),
  PlannerActivityDef(code: 'RC', label: 'RC - Regular Connect'),
  PlannerActivityDef(code: 'RA', label: 'RA - Recruiting Approach'),
];

String plannerActivityLabel(String code) {
  return kPlannerActivities
      .firstWhere((a) => a.code == code, orElse: () => const PlannerActivityDef(code: '', label: 'Unscheduled'))
      .label;
}

/// Matches the original's day-total badge threshold (points-green vs points-red).
const int kDailyPointsGoal = 20;

/// Malaysia MDRT 2027 qualification tiers, based on calendar-year-2026
/// production (Commission=FYC, Income=FYP, Premium=TPC/PTPC in our model).
/// Source: MDRT Malaysia 2027-requirement table (member-supplied reference
/// image, dated for 2026 production).
class MdrtTier {
  final String id; // 'member' | 'cot' | 'tot'
  final String label;
  final String shortLabel;
  final double commission; // -> FYC target
  final double income; // -> FYP target
  final double premium; // -> TPC (ptpc) target
  const MdrtTier({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.commission,
    required this.income,
    required this.premium,
  });
}

const List<MdrtTier> kMdrtTiers = [
  MdrtTier(
    id: 'member',
    label: 'MDRT Member',
    shortLabel: 'MDRT',
    commission: 132800,
    income: 230100,
    premium: 398400,
  ),
  MdrtTier(
    id: 'cot',
    label: 'Court of the Table',
    shortLabel: 'COT',
    commission: 398400,
    income: 690300,
    premium: 1195200,
  ),
  MdrtTier(
    id: 'tot',
    label: 'Top of the Table',
    shortLabel: 'TOT',
    commission: 796800,
    income: 1380600,
    premium: 2390400,
  ),
];

MdrtTier mdrtTierById(String id) => kMdrtTiers.firstWhere((t) => t.id == id, orElse: () => kMdrtTiers.first);
