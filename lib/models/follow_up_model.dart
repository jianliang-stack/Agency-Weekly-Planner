import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// Maps to `users/{uid}/followUps/{followUpId}`.
class FollowUpModel extends Equatable {
  final String id;
  final String client;
  final DateTime date;
  final String particular;
  final bool resolved; // improvement over the original, which had no way to close a follow-up
  final DateTime? createdAt;

  const FollowUpModel({
    this.id = '',
    required this.client,
    required this.date,
    required this.particular,
    this.resolved = false,
    this.createdAt,
  });

  factory FollowUpModel.fromMap(String id, Map<String, dynamic> map) {
    return FollowUpModel(
      id: id,
      client: map['client'] as String? ?? '',
      date: (map['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      particular: map['particular'] as String? ?? '',
      resolved: map['resolved'] as bool? ?? false,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  factory FollowUpModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snap) {
    return FollowUpModel.fromMap(snap.id, snap.data() ?? const {});
  }

  Map<String, dynamic> toMap() {
    return {
      'client': client,
      'date': Timestamp.fromDate(date),
      'particular': particular,
      'resolved': resolved,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
    };
  }

  FollowUpModel copyWith({bool? resolved}) {
    return FollowUpModel(
      id: id,
      client: client,
      date: date,
      particular: particular,
      resolved: resolved ?? this.resolved,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [id, client, date, particular, resolved];
}
