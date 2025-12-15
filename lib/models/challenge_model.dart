import 'package:cloud_firestore/cloud_firestore.dart';

class Challenge {
  final String id;
  final String initiatorId;
  final String opponentId;
  final DateTime startDate;
  final DateTime endDate;
  final int durationDays;
  final int initiatorBetPoints;
  final int opponentBetPoints;
  final String status; // 'pending', 'accepted', 'rejected', 'completed'
  final int initiatorStreakAtStart;
  final int opponentStreakAtStart;
  final int? winnerId;
  final String winnerType; // 'initiator', 'opponent', 'draw'

  Challenge({
    required this.id,
    required this.initiatorId,
    required this.opponentId,
    required this.startDate,
    required this.endDate,
    required this.durationDays,
    required this.initiatorBetPoints,
    required this.opponentBetPoints,
    required this.status,
    required this.initiatorStreakAtStart,
    required this.opponentStreakAtStart,
    this.winnerId,
    required this.winnerType,
  });

  factory Challenge.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return Challenge(
      id: doc.id,
      initiatorId: data['initiatorId'] ?? '',
      opponentId: data['opponentId'] ?? '',
      startDate: (data['startDate'] as Timestamp).toDate(),
      endDate: (data['endDate'] as Timestamp).toDate(),
      durationDays: data['durationDays'] ?? 0,
      initiatorBetPoints: data['initiatorBetPoints'] ?? 0,
      opponentBetPoints: data['opponentBetPoints'] ?? 0,
      status: data['status'] ?? 'pending',
      initiatorStreakAtStart: data['initiatorStreakAtStart'] ?? 0,
      opponentStreakAtStart: data['opponentStreakAtStart'] ?? 0,
      winnerId: data['winnerId'],
      winnerType: data['winnerType'] ?? '',
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'initiatorId': initiatorId,
      'opponentId': opponentId,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'durationDays': durationDays,
      'initiatorBetPoints': initiatorBetPoints,
      'opponentBetPoints': opponentBetPoints,
      'status': status,
      'initiatorStreakAtStart': initiatorStreakAtStart,
      'opponentStreakAtStart': opponentStreakAtStart,
      'winnerId': winnerId,
      'winnerType': winnerType,
    };
  }
}