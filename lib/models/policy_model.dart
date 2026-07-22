import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// Maps to `users/{uid}/policies/{policyId}`.
/// Field names mirror the pol_* form inputs in the Monthly Policies Record.
class PolicyModel extends Equatable {
  final String id;
  final DateTime date;
  final String name;
  final String plan;
  final String mode; // 'Cash' | 'Credit Card' | 'Online Transfer'
  final double fyp;
  final double ptpc;
  final double fyc;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const PolicyModel({
    this.id = '',
    required this.date,
    required this.name,
    required this.plan,
    required this.mode,
    required this.fyp,
    required this.ptpc,
    required this.fyc,
    this.createdAt,
    this.updatedAt,
  });

  factory PolicyModel.fromMap(String id, Map<String, dynamic> map) {
    return PolicyModel(
      id: id,
      date: (map['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      name: map['name'] as String? ?? '',
      plan: map['plan'] as String? ?? '',
      mode: map['mode'] as String? ?? 'Cash',
      fyp: (map['fyp'] as num?)?.toDouble() ?? 0,
      ptpc: (map['ptpc'] as num?)?.toDouble() ?? 0,
      fyc: (map['fyc'] as num?)?.toDouble() ?? 0,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  factory PolicyModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snap) {
    return PolicyModel.fromMap(snap.id, snap.data() ?? const {});
  }

  Map<String, dynamic> toMap() {
    return {
      'date': Timestamp.fromDate(date),
      'name': name,
      'plan': plan,
      'mode': mode,
      'fyp': fyp,
      'ptpc': ptpc,
      'fyc': fyc,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  @override
  List<Object?> get props => [id, date, name, plan, mode, fyp, ptpc, fyc];
}
