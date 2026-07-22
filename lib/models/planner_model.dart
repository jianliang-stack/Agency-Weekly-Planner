import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import '../constants/app_constants.dart';

/// One hour-slot row in the Daily Schedule Planner grid.
class PlannerSlot extends Equatable {
  final String hour; // e.g. "08:00 AM", matches kPlannerHours entries
  final String activityCode; // '' | 'A' | 'P' | 'F' | 'C' | 'R' | 'S' | 'RC' | 'RA'
  final String remarks;
  // Checklist completion state, driven by AdvisorDashboardScreen's "Today's
  // Schedule" checklist — the original Daily Schedule Planner grid doesn't
  // surface this (it's a plain activity/remarks table), but the field lives
  // here so both views share one source of truth per plannerWeeks/{weekId} doc.
  final bool done;

  const PlannerSlot({required this.hour, this.activityCode = '', this.remarks = '', this.done = false});

  bool get isEmpty => activityCode.isEmpty && remarks.isEmpty;
  String get activityLabel => plannerActivityLabel(activityCode);

  factory PlannerSlot.fromMap(Map<String, dynamic> map) {
    return PlannerSlot(
      hour: map['hour'] as String? ?? '',
      activityCode: map['activityCode'] as String? ?? '',
      remarks: map['remarks'] as String? ?? '',
      done: map['done'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() => {'hour': hour, 'activityCode': activityCode, 'remarks': remarks, 'done': done};

  PlannerSlot copyWith({String? activityCode, String? remarks, bool? done}) {
    return PlannerSlot(
      hour: hour,
      activityCode: activityCode ?? this.activityCode,
      remarks: remarks ?? this.remarks,
      done: done ?? this.done,
    );
  }

  @override
  List<Object?> get props => [hour, activityCode, remarks, done];
}

/// Maps to `users/{uid}/plannerWeeks/{weekId}`. Doc ID = ISO week string, e.g. "2026-W28".
class PlannerWeekModel extends Equatable {
  final String weekId;
  final Map<String, List<PlannerSlot>> days; // key: Mon..Sun
  final DateTime? updatedAt;

  const PlannerWeekModel({required this.weekId, required this.days, this.updatedAt});

  /// A week with every day pre-filled with empty slots for all kPlannerHours,
  /// used when no document exists yet for the selected week.
  factory PlannerWeekModel.empty(String weekId) {
    return PlannerWeekModel(
      weekId: weekId,
      days: {
        for (final day in kMatrixDays)
          day: [for (final hour in kPlannerHours) PlannerSlot(hour: hour)],
      },
    );
  }

  factory PlannerWeekModel.fromMap(String weekId, Map<String, dynamic> map) {
    final rawDays = (map['days'] as Map<String, dynamic>?) ?? const {};
    final days = <String, List<PlannerSlot>>{};
    for (final day in kMatrixDays) {
      final rawSlots = (rawDays[day] as List<dynamic>?) ?? const [];
      days[day] = rawSlots.isNotEmpty
          ? rawSlots.map((s) => PlannerSlot.fromMap(Map<String, dynamic>.from(s as Map))).toList()
          : [for (final hour in kPlannerHours) PlannerSlot(hour: hour)];
    }
    return PlannerWeekModel(
      weekId: weekId,
      days: days,
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  factory PlannerWeekModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snap) {
    if (!snap.exists) return PlannerWeekModel.empty(snap.id);
    return PlannerWeekModel.fromMap(snap.id, snap.data() ?? const {});
  }

  Map<String, dynamic> toMap() {
    return {
      'weekId': weekId,
      'days': days.map((day, slots) => MapEntry(day, slots.map((s) => s.toMap()).toList())),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  PlannerWeekModel copyWithSlot(String day, int hourIndex, PlannerSlot slot) {
    final updatedDay = List<PlannerSlot>.from(days[day] ?? const []);
    updatedDay[hourIndex] = slot;
    return PlannerWeekModel(weekId: weekId, days: {...days, day: updatedDay}, updatedAt: updatedAt);
  }

  @override
  List<Object?> get props => [weekId, days];
}
