import 'package:cloud_firestore/cloud_firestore.dart';
class Badge {
  final String id;
  final String name;
  final String description;
  final String icon;
  final String type; // 'streak', 'points', 'leaderboard', 'checkins'
  final int requirement; // Yêu cầu để unlock
  final DateTime? unlockedAt; // Thay đổi: Cho phép null
  final bool isUnlocked;

  Badge({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.type,
    required this.requirement,
    this.unlockedAt, // Không bắt buộc
    required this.isUnlocked,
  });

  factory Badge.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return Badge(
      id: doc.id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      icon: data['icon'] ?? '',
      type: data['type'] ?? '',
      requirement: data['requirement'] ?? 0,
      unlockedAt: data['unlockedAt'] != null
          ? (data['unlockedAt'] as Timestamp).toDate()
          : null, //  Có thể null
      isUnlocked: data['isUnlocked'] ?? false,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'description': description,
      'icon': icon,
      'type': type,
      'requirement': requirement,
      'unlockedAt': unlockedAt != null ? Timestamp.fromDate(unlockedAt!) : null,
      'isUnlocked': isUnlocked,
    };
  }
}