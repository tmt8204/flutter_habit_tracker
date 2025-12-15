import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:habit_tracker/models/badge_modal.dart';
import 'package:habit_tracker/models/challenge_model.dart';
import 'package:habit_tracker/models/gift_log_model.dart';
import 'package:habit_tracker/viewmodels/badge_viewmodel.dart';
import '../models/user_model.dart';
import '../models/habit_model.dart';
import '../models/checkin_model.dart';

class FirestoreService {

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ============ USER OPERATIONS ============

  // Check if user exists
  Future<bool> userExists(String userId) async {
    final doc = await _db.collection('users').doc(userId).get();
    return doc.exists;
  }

  // Create user profile
  Future<void> createUserProfile(UserModel user) async {
    await _db.collection('users').doc(user.id).set(user.toFirestore());
  }

  // Get user profile
  Future<UserModel> getUserProfile(String userId) async {
    final doc = await _db.collection('users').doc(userId).get();
    if (!doc.exists) {
      throw Exception('User not found');
    }
    return UserModel.fromFirestore(doc);
  }

  // Update user profile
  Future<void> updateUserProfile(UserModel user) async {
    await _db.collection('users').doc(user.id).update(user.toFirestore());
  }

  // ============ HABIT OPERATIONS ============

  // Create habit
  Future<void> createHabit(HabitModel habit) async {
    await _db.collection('habits').doc(habit.id).set(habit.toFirestore());
  }

  // Get user habits (real-time stream)
  Stream<List<HabitModel>> getUserHabitsStream(String userId) {
    return _db
        .collection('habits')
        .where('userId', isEqualTo: userId)
        .where('isActive', isEqualTo: true)
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => HabitModel.fromFirestore(doc)).toList();
    });
  }

  // Get user habits (one-time)
  Future<List<HabitModel>> getUserHabits(String userId) async {
    final snapshot = await _db
        .collection('habits')
        .where('userId', isEqualTo: userId)
        .where('isActive', isEqualTo: true)
        .orderBy('createdAt', descending: false)
        .get();

    return snapshot.docs.map((doc) => HabitModel.fromFirestore(doc)).toList();
  }

  // Get single habit
  Future<HabitModel> getHabit(String habitId) async {
    final doc = await _db.collection('habits').doc(habitId).get();
    if (!doc.exists) {
      throw Exception('Habit not found');
    }
    return HabitModel.fromFirestore(doc);
  }

  // Update habit
  Future<void> updateHabit(HabitModel habit) async {
    await _db.collection('habits').doc(habit.id).update(habit.toFirestore());
  }

  // Delete habit and all related check-ins
  Future<void> deleteHabit(String habitId) async {
    final userId = FirebaseAuth.instance.currentUser?.uid; // Lấy UID hiện tại
    if (userId == null) {
      throw Exception('Người dùng chưa được xác thực');
    }

    try {
      await _db.runTransaction((transaction) async {
        // Lấy tài liệu habit
        final habitDoc = _db.collection('habits').doc(habitId);
        final habitSnapshot = await transaction.get(habitDoc);
        if (!habitSnapshot.exists) {
          throw Exception('Thói quen không tồn tại');
        }
        if (habitSnapshot.data()?['userId'] != userId) {
          throw Exception('Bạn không có quyền xóa thói quen này');
        }

        // Xóa tất cả check-ins liên quan thuộc về userId
        final checkinSnapshot = await _db
            .collection('checkins')
            .where('habitId', isEqualTo: habitId)
            .where('userId', isEqualTo: userId) // Lọc theo userId
            .get();
        for (var doc in checkinSnapshot.docs) {
          transaction.delete(doc.reference);
        }

        // Xóa tài liệu habit
        transaction.delete(habitDoc);
      });
    } catch (e) {
      print('Lỗi khi xóa thói quen: $e');
      throw e;
    }
  }

  // ============ CHECKIN OPERATIONS ============

  // Check if habit checked in today
  Future<bool> isHabitCheckedInToday(String habitId) async {
    final today = DateTime.now(); // Múi giờ +07
    final startOfDay = DateTime(today.year, today.month, today.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    try {
      // Kiểm tra check-in trong ngày hôm nay
      final checkinSnapshot = await _db
          .collection('checkins')
          .where('habitId', isEqualTo: habitId)
          .where(
          'checkinDate', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
          .where('checkinDate', isLessThan: Timestamp.fromDate(endOfDay))
          .limit(1)
          .get();

      return checkinSnapshot.docs.isNotEmpty;
    } catch (e) {
      print('Lỗi khi kiểm tra check-in: $e');
      return false;
    }
  }

  // Check in habit
  Future<void> checkInHabit(String userId, String habitId) async {
    // Check if already checked in today
    if (await isHabitCheckedInToday(habitId)) {
      throw Exception('Already checked in today');
    }

    // Create check-in record
    final checkin = CheckinModel(
      id: _db
          .collection('checkins')
          .doc()
          .id,
      userId: userId,
      habitId: habitId,
      checkinDate: DateTime.now(),
      pointsEarned: 10,
      coinsEarned: 10,
      streakCount: await _calculateStreak(habitId),
    );
    print('Creating check-in: ${checkin.toFirestore()}');
    await _db.collection('checkins').doc(checkin.id).set(checkin.toFirestore());

    // Update user stats
    print('Updating user stats for userId: $userId');
    await _updateUserStats(userId, checkin.pointsEarned, checkin.coinsEarned);
  }

  // Calculate streak for habit
  Future<int> _calculateStreak(String habitId) async {
    final snapshot = await _db
        .collection('checkins')
        .where('habitId', isEqualTo: habitId)
        .orderBy('checkinDate', descending: true)
        .limit(30)
        .get();

    if (snapshot.docs.isEmpty) return 1;

    int streak = 1;
    DateTime lastDate = DateTime.now();

    for (var doc in snapshot.docs) {
      final checkin = CheckinModel.fromFirestore(doc);
      final daysDiff = lastDate
          .difference(checkin.dateOnly)
          .inDays;

      if (daysDiff == 1) {
        streak++;
        lastDate = checkin.dateOnly;
      } else if (daysDiff > 1) {
        break;
      }
    }

    return streak;
  }

  // Update user stats after check-in
  Future<void> _updateUserStats(String userId, int points, int coins) async {
    final userDoc = _db.collection('users').doc(userId);
    final user = await getUserProfile(userId);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final lastCheckin = user.lastCheckinDate;

    int newStreak = user.currentStreak;

    if (lastCheckin != null) {
      final lastCheckinDate = DateTime(
        lastCheckin.year,
        lastCheckin.month,
        lastCheckin.day,
      );
      final daysDiff = today.difference(lastCheckinDate).inDays;

      if (daysDiff == 1) {
        newStreak++;
      } else if (daysDiff > 1) {
        newStreak = 1;
      }
    } else {
      newStreak = 1;
    }

    final newPoints = user.totalPoints + points;
    final newLevel = _calculateTreeLevel(newPoints);
    final newCoins = user.totalCoins + coins;

    await userDoc.update({
      'totalPoints': newPoints,
      'totalCoins': newCoins,
      'currentStreak': newStreak,
      'longestStreak': newStreak > user.longestStreak ? newStreak : user.longestStreak,
      'treeLevel': newLevel,
      'lastCheckinDate': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // Kiểm tra và unlock huy hiệu
    await _checkAndUnlockBadges(userId, newStreak, newPoints);
  }
  Future<void> checkBadgesForCurrentUser(String userId) async {
    try {
      final user = await getUserProfile(userId);
      print('🔍 Kiểm tra badge cho user: $userId');
      print('   - currentStreak: ${user.currentStreak}');
      print('   - totalPoints: ${user.totalPoints}');

      // Gọi hàm kiểm tra badge
      await _checkAndUnlockBadges(userId, user.currentStreak, user.totalPoints);
    } catch (e) {
      print('❌ Lỗi khi kiểm tra badge: $e');
    }
  }

  /// Kiểm tra điều kiện unlock huy hiệu
  Future<void> _checkAndUnlockBadges(
      String userId,
      int currentStreak,
      int totalPoints,
      ) async {
    try {
      print('🔍 DEBUG: Kiểm tra badge cho user: $userId');
      print('   - currentStreak: $currentStreak');
      print('   - totalPoints: $totalPoints');

      // Danh sách badge mặc định
      final defaultBadges = [
        {'id': 'streak_7', 'name': 'Chuỗi 7 ngày', 'icon': '🔥'},
        {'id': 'streak_30', 'name': 'Chuỗi 30 ngày', 'icon': '🌟'},
        {'id': 'streak_100', 'name': 'Chuỗi 100 ngày', 'icon': '👑'},
        {'id': 'streak_365', 'name': 'Chuỗi 1 năm', 'icon': '🌈'},
        {'id': 'streak_1000', 'name': 'Chuỗi 1000 ngày', 'icon': '💎'},
        {'id': 'points_100', 'name': '100 Điểm', 'icon': '💯'},
        {'id': 'points_500', 'name': '500 Điểm', 'icon': '🎯'},
        {'id': 'points_1000', 'name': '1000 Điểm', 'icon': '🏆'},
        {'id': 'points_5000', 'name': '5000 Điểm', 'icon': '⭐'},
        {'id': 'points_10000', 'name': '10000 Điểm', 'icon': '✨'},
      ];

      // Lấy danh sách huy hiệu của user
      final badgesSnapshot = await _db
          .collection('users')
          .doc(userId)
          .collection('badges')
          .get();

      print('   - Badges hiện có: ${badgesSnapshot.docs.length}');
      final existingBadgeIds = badgesSnapshot.docs.map((doc) => doc.id).toSet();

      // Kiểm tra và tạo badge nếu chưa có
      for (var defaultBadge in defaultBadges) {
        final badgeId = defaultBadge['id']!;

        if (!existingBadgeIds.contains(badgeId)) {
          print('   ✨ Tạo badge mới: $badgeId');
          await _db
              .collection('users')
              .doc(userId)
              .collection('badges')
              .doc(badgeId)
              .set({
            'name': defaultBadge['name'],
            'icon': defaultBadge['icon'],
            'description': 'Badge',
            'isUnlocked': false,
            'unlockedAt': null,
          });
        }
      }

      // Sau đó kiểm tra và unlock
      final updatedBadgesSnapshot = await _db
          .collection('users')
          .doc(userId)
          .collection('badges')
          .get();

      print('   - Bắt đầu kiểm tra unlock...');
      for (var badgeDoc in updatedBadgesSnapshot.docs) {
        final badgeId = badgeDoc.id;
        final badgeData = badgeDoc.data();
        final isUnlocked = badgeData['isUnlocked'] ?? false;

        if (isUnlocked) continue;

        bool shouldUnlock = false;
        String reason = '';

        if (badgeId == 'streak_7' && currentStreak >= 7) {
          shouldUnlock = true;
          reason = 'currentStreak ($currentStreak) >= 7';
        } else if (badgeId == 'streak_30' && currentStreak >= 30) {
          shouldUnlock = true;
          reason = 'currentStreak ($currentStreak) >= 30';
        } else if (badgeId == 'streak_100' && currentStreak >= 100) {
          shouldUnlock = true;
          reason = 'currentStreak ($currentStreak) >= 100';
        } else if (badgeId == 'streak_365' && currentStreak >= 365) {
          shouldUnlock = true;
          reason = 'currentStreak ($currentStreak) >= 365';
        } else if (badgeId == 'streak_1000' && currentStreak >= 1000) {
          shouldUnlock = true;
          reason = 'currentStreak ($currentStreak) >= 1000';
        } else if (badgeId == 'points_100' && totalPoints >= 100) {
          shouldUnlock = true;
          reason = 'totalPoints ($totalPoints) >= 100';
        } else if (badgeId == 'points_500' && totalPoints >= 500) {
          shouldUnlock = true;
          reason = 'totalPoints ($totalPoints) >= 500';
        } else if (badgeId == 'points_1000' && totalPoints >= 1000) {
          shouldUnlock = true;
          reason = 'totalPoints ($totalPoints) >= 1000';
        } else if (badgeId == 'points_5000' && totalPoints >= 5000) {
          shouldUnlock = true;
          reason = 'totalPoints ($totalPoints) >= 5000';
        } else if (badgeId == 'points_10000' && totalPoints >= 10000) {
          shouldUnlock = true;
          reason = 'totalPoints ($totalPoints) >= 10000';
        }

        if (shouldUnlock) {
          print('   🔓 UNLOCK: $badgeId ($reason)');
          await unlockBadge(userId, badgeId);
        } else {
          print('   🔒 LOCKED: $badgeId (không đủ điều kiện)');
        }
      }
    } catch (e) {
      print('❌ Lỗi khi kiểm tra huy hiệu: $e');
    }
  }

  // Calculate tree level based on points
  int _calculateTreeLevel(int points) {
    if (points < 100) return 0;
    if (points < 300) return 1;
    if (points < 600) return 2;
    if (points < 1000) return 3;
    return 4;
  }

  // Get habit check-ins history
  Future<List<CheckinModel>> getHabitCheckins(String habitId,
      {int limit = 30}) async {
    final snapshot = await _db
        .collection('checkins')
        .where('habitId', isEqualTo: habitId)
        .orderBy('checkinDate', descending: true)
        .limit(limit)
        .get();

    return snapshot.docs.map((doc) => CheckinModel.fromFirestore(doc)).toList();
  }

  Future<List<CheckinModel>> getUserCheckins(String userId,
      {int days = 30}) async {
    final endDate = DateTime.now();
    final startDate = endDate.subtract(Duration(days: days));

    // 1. Lấy danh sách habit đang active
    final habitSnapshot = await _db
        .collection('habits')
        .where('userId', isEqualTo: userId)
        .where('isActive', isEqualTo: true)
        .get();

    final activeHabitIds = habitSnapshot.docs.map((doc) => doc.id).toList();
    if (activeHabitIds.isEmpty) return [];

    // 2. Lấy check-ins thuộc habit đang active trong khoảng thời gian
    final checkinSnapshot = await _db
        .collection('checkins')
        .where('userId', isEqualTo: userId)
        .where('habitId', whereIn: activeHabitIds)
        .where(
        'checkinDate', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
        .orderBy('checkinDate', descending: true)
        .get();

    // 3. Chuyển thành model
    return checkinSnapshot.docs.map((doc) => CheckinModel.fromFirestore(doc))
        .toList();
  }

  // Get total habits count
  Future<int> getUserHabitsCount(String userId) async {
    final snapshot = await _db
        .collection('habits')
        .where('userId', isEqualTo: userId)
        .where('isActive', isEqualTo: true)
        .get();

    return snapshot.docs.length;
  }

  // Get total habits count
  Future<int> getUserHabitsCountIsDeleted(String userId) async {
    final snapshot = await _db
        .collection('habits')
        .where('userId', isEqualTo: userId)
        .where('isActive', isEqualTo: false)
        .get();

    return snapshot.docs.length;
  }

  // Get total check-ins count
  Future<int> getUserCheckinsCount(String userId) async {
    // 1. Lấy danh sách habit đang active
    final habitSnapshot = await _db
        .collection('habits')
        .where('userId', isEqualTo: userId)
        .where('isActive', isEqualTo: true)
        .get();

    final activeHabitIds = habitSnapshot.docs.map((doc) => doc.id).toList();

    if (activeHabitIds.isEmpty) return 0;

    // 2. Lấy số check-ins chỉ của habit đang active
    final checkinSnapshot = await _db
        .collection('checkins')
        .where('userId', isEqualTo: userId)
        .where('habitId', whereIn: activeHabitIds)
        .get();

    return checkinSnapshot.docs.length;
  }


  // Lấy danh sách người dùng cho bảng xếp hạng
  Future<List<UserModel>> getLeaderboard({int limit = 100}) async {
    try {
      final snapshot = await _db
          .collection('users')
          .orderBy('totalPoints', descending: true) // Sắp xếp theo điểm chuỗi
          .orderBy('treeLevel', descending: true) // Sắp xếp phụ theo cấp độ
          .orderBy('updatedAt', descending: true) // Phụ thêm nếu cần
          .limit(limit)
          .get();
      return snapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
    } catch (e) {
      print('Lỗi khi lấy bảng xếp hạng: $e');
      throw Exception('Không thể lấy dữ liệu bảng xếp hạng');
    }
  }

  Future<List<CheckinModel>> getCheckins(String userId,
      DateTime startDate,
      DateTime endDate,) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('checkins')
          .where('userId', isEqualTo: userId)
          .where(
          'checkinDate', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
          .where('checkinDate', isLessThan: Timestamp.fromDate(endDate))
          .get();
      return snapshot.docs.map((doc) => CheckinModel.fromFirestore(doc))
          .toList();
    } catch (e) {
      throw Exception('Error fetching check-ins: $e');
    }
  }

  // Thêm vào FirestoreService class

// ============ BADGE OPERATIONS ============

  /// Lấy danh sách huy hiệu của user
  Future<List<Badge>> getUserBadges(String userId) async {
    try {
      final snapshot = await _db
          .collection('users')
          .doc(userId)
          .collection('badges')
          .get();

      return snapshot.docs.map((doc) => Badge.fromFirestore(doc)).toList();
    } catch (e) {
      print('Lỗi khi lấy huy hiệu: $e');
      return [];
    }
  }

  /// Mở khóa huy hiệu cho user
  Future<void> unlockBadge(String userId, String badgeId) async {
    try {
      final badgeRef = _db
          .collection('users')
          .doc(userId)
          .collection('badges')
          .doc(badgeId);

      final badgeDoc = await badgeRef.get();

      if (!badgeDoc.exists) {
        // Nếu huy hiệu chưa tồn tại, tạo mới
        await badgeRef.set({
          'isUnlocked': true,
          'unlockedAt': FieldValue.serverTimestamp(),
        });
      } else {
        // Nếu đã tồn tại nhưng chưa mở khóa
        if (!(badgeDoc.data()?['isUnlocked'] ?? false)) {
          await badgeRef.update({
            'isUnlocked': true,
            'unlockedAt': FieldValue.serverTimestamp(),
          });
        }
      }

      print('✅ Đã mở khóa huy hiệu: $badgeId cho user: $userId');
    } catch (e) {
      print('❌ Lỗi khi mở khóa huy hiệu: $e');
    }
  }

  /// Khởi tạo huy hiệu mặc định cho user mới
  Future<void> initializeUserBadges(String userId) async {
    try {
      final batch = _db.batch();
      final defaultBadges = BadgeViewModel.getDefaultBadges();

      for (var badge in defaultBadges) {
        final badgeRef = _db
            .collection('users')
            .doc(userId)
            .collection('badges')
            .doc(badge['id']);

        batch.set(badgeRef, {
          'name': badge['name'],
          'description': badge['description'],
          'icon': badge['icon'],
          'type': badge['type'],
          'requirement': badge['requirement'],
          'isUnlocked': false,
          'unlockedAt': null,
        });
      }

      await batch.commit();
      print('✅ Đã khởi tạo huy hiệu mặc định cho user: $userId');
    } catch (e) {
      print('❌ Lỗi khi khởi tạo huy hiệu: $e');
    }
  }

// ============ CHALLENGE OPERATIONS ============

  /// Tạo thách đấu mới
  Future<void> createChallenge(Challenge challenge) async {
    try {
      // Tạo document ID
      final challengeId = _db.collection('challenges').doc().id;

      await _db.collection('challenges').doc(challengeId).set({
        'id': challengeId,
        'initiatorId': challenge.initiatorId,
        'opponentId': challenge.opponentId,
        'startDate': Timestamp.fromDate(challenge.startDate),
        'endDate': Timestamp.fromDate(challenge.endDate),
        'durationDays': challenge.durationDays,
        'initiatorBetPoints': challenge.initiatorBetPoints,
        'opponentBetPoints': challenge.opponentBetPoints,
        'status': challenge.status,
        'initiatorStreakAtStart': challenge.initiatorStreakAtStart,
        'opponentStreakAtStart': challenge.opponentStreakAtStart,
        'winnerId': null,
        'winnerType': '',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Gửi thông báo cho đối thủ
      await _sendChallengeNotification(
        challenge.opponentId,
        '${challenge.initiatorId} thách bạn giữ chuỗi dài nhất trong ${challenge.durationDays} ngày!',
        'challenge_received',
        challengeId,
      );

      print('✅ Thách đấu đã được tạo: $challengeId');
    } catch (e) {
      print('❌ Lỗi khi tạo thách đấu: $e');
      throw Exception('Không thể tạo thách đấu: $e');
    }
  }

  /// Cập nhật trạng thái thách đấu
  Future<void> updateChallengeStatus(
      String challengeId,
      String status,
      int streakAtStart,
      ) async {
    try {
      await _db.collection('challenges').doc(challengeId).update({
        'status': status,
        'opponentStreakAtStart': streakAtStart,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      print('✅ Cập nhật trạng thái thách đấu: $challengeId -> $status');
    } catch (e) {
      print('❌ Lỗi khi cập nhật thách đấu: $e');
      throw Exception('Không thể cập nhật thách đấu: $e');
    }
  }

  /// Lấy danh sách thách đấu của user
  Future<List<Challenge>> getUserChallenges(String userId) async {
    try {
      final snapshot = await _db
          .collection('challenges')
          .where('initiatorId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();

      final challengesAsInitiator = snapshot.docs
          .map((doc) => Challenge.fromFirestore(doc))
          .toList();

      // Lấy thách đấu mà user là đối thủ
      final opponentSnapshot = await _db
          .collection('challenges')
          .where('opponentId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();

      final challengesAsOpponent = opponentSnapshot.docs
          .map((doc) => Challenge.fromFirestore(doc))
          .toList();

      // Gộp và sắp xếp theo thời gian
      final allChallenges = [...challengesAsInitiator, ...challengesAsOpponent];
      allChallenges.sort((a, b) => b.startDate.compareTo(a.startDate));

      return allChallenges;
    } catch (e) {
      print('Lỗi khi lấy thách đấu: $e');
      return [];
    }
  }

  /// Hoàn thành thách đấu (so sánh streak cuối cùng)
  Future<void> completeChallenges() async {
    try {
      final now = DateTime.now();

      final snapshot = await _db
          .collection('challenges')
          .where('status', isEqualTo: 'accepted')
          .where('endDate', isLessThan: Timestamp.fromDate(now))
          .get();

      for (var doc in snapshot.docs) {
        final challenge = Challenge.fromFirestore(doc);

        // Lấy streak hiện tại của cả 2 người
        final initiatorUser = await getUserProfile(challenge.initiatorId);
        final opponentUser = await getUserProfile(challenge.opponentId);

        String winnerId = '';
        String winnerType = '';

        if (initiatorUser.currentStreak > opponentUser.currentStreak) {
          winnerId = challenge.initiatorId;
          winnerType = 'initiator';

          // Cộng điểm cho winner
          await _addChallengeReward(
            challenge.initiatorId,
            (challenge.initiatorBetPoints * 2.5).toInt(),
            'Thắng thách đấu: +${(challenge.initiatorBetPoints * 2.5).toInt()} điểm',
          );
        } else if (opponentUser.currentStreak > initiatorUser.currentStreak) {
          winnerId = challenge.opponentId;
          winnerType = 'opponent';

          await _addChallengeReward(
            challenge.opponentId,
            (challenge.opponentBetPoints * 2.5).toInt(),
            'Thắng thách đấu: +${(challenge.opponentBetPoints * 2.5).toInt()} điểm',
          );
        } else {
          winnerType = 'draw';
        }

        // Cập nhật thách đấu
        await _db.collection('challenges').doc(challenge.id).update({
          'status': 'completed',
          'winnerId': winnerId,
          'winnerType': winnerType,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        print('✅ Hoàn thành thách đấu: ${challenge.id} - Winner: $winnerType');
      }
    } catch (e) {
      print('❌ Lỗi khi hoàn thành thách đấu: $e');
    }
  }

  /// Thêm phần thưởng cho người thắng thách đấu
  Future<void>_addChallengeReward(
      String userId,
      int rewardAmount, // Đây là số lượng điểm thưởng (Ví dụ: 50 * 2.5 = 125)
      String message,
      ) async {
    try {
      final user = await getUserProfile(userId);

      // 1. Tính toán Điểm mới
      final newPoints = user.totalPoints + rewardAmount;
      final newLevel = _calculateTreeLevel(newPoints);

      // 2. Tính toán Coin mới (Ví dụ: Thưởng coin bằng đúng số điểm thưởng)
      // Bạn có thể chỉnh tỷ lệ ở đây, ví dụ: rewardAmount ~/ 2 (chia đôi) nếu muốn ít coin hơn
      final newCoins = user.totalCoins + rewardAmount;

      // 3. Cập nhật cả 2 trường vào Firestore
      await _db.collection('users').doc(userId).update({
        'totalPoints': newPoints,
        'totalCoins': newCoins, // <--- THÊM DÒNG NÀY ĐỂ CỘNG COIN
        'treeLevel': newLevel,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // (Tùy chọn) Gửi thông báo
      await _sendNotification(
          userId,
          'Chúc mừng! Bạn thắng thách đấu và nhận: +$rewardAmount Điểm & +$rewardAmount Coin 💰',
          'challenge_won',
          ''
      );

      print('✅ Đã cộng thưởng: +$rewardAmount points/coins cho user $userId');
    } catch (e) {
      print('❌ Lỗi khi thêm phần thưởng: $e');
    }
  }

// ============ GIFT OPERATIONS ============

  /// Gửi vật phẩm cho bạn bè
  Future<void> sendGift(GiftLog gift) async {
    try {
      final sender = await getUserProfile(gift.senderId);

      // Kiểm tra sender có vật phẩm không
      final quantity = sender.inventory[gift.itemId] ?? 0;
      if (quantity < gift.quantity) {
        throw Exception('Không đủ vật phẩm để gửi');
      }

      // Trừ vật phẩm từ sender
      final senderInventory = {...sender.inventory};
      senderInventory[gift.itemId] = (senderInventory[gift.itemId] ?? 0) - gift.quantity;

      await _db.collection('users').doc(gift.senderId).update({
        'inventory': senderInventory,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Lưu gift log
      final giftId = _db.collection('gifts').doc().id;
      await _db.collection('gifts').doc(giftId).set({
        'id': giftId,
        'senderId': gift.senderId,
        'recipientId': gift.recipientId,
        'itemId': gift.itemId,
        'quantity': gift.quantity,
        'message': gift.message,
        'sentAt': FieldValue.serverTimestamp(),
        'isReceived': false,
        'receivedAt': null,
      });

      // Gửi thông báo
      await _sendNotification(
        gift.recipientId,
        '${sender.displayName ?? 'Bạn bè'} đã gửi cho bạn ${gift.quantity}x vật phẩm!',
        'gift_received',
        giftId,
      );

      print('✅ Đã gửi vật phẩm: $giftId');
    } catch (e) {
      print('❌ Lỗi khi gửi vật phẩm: $e');
      throw Exception('Không thể gửi vật phẩm: $e');
    }
  }

  /// Nhận vật phẩm
  Future<void> receiveGift(String giftId) async {
    try {
      final giftDoc = await _db.collection('gifts').doc(giftId).get();
      if (!giftDoc.exists) {
        throw Exception('Quà tặng không tồn tại');
      }

      final gift = GiftLog.fromFirestore(giftDoc);

      // Thêm vật phẩm vào inventory của recipient
      final recipient = await getUserProfile(gift.recipientId);
      final recipientInventory = {...recipient.inventory};
      recipientInventory[gift.itemId] = (recipientInventory[gift.itemId] ?? 0) + gift.quantity;

      await _db.collection('users').doc(gift.recipientId).update({
        'inventory': recipientInventory,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Cập nhật gift log
      await _db.collection('gifts').doc(giftId).update({
        'isReceived': true,
        'receivedAt': FieldValue.serverTimestamp(),
      });

      print('✅ Đã nhận vật phẩm: $giftId');
    } catch (e) {
      print('❌ Lỗi khi nhận vật phẩm: $e');
      throw Exception('Không thể nhận vật phẩm: $e');
    }
  }

  /// Lấy danh sách quà tặng chưa nhận của user
  Future<List<GiftLog>> getReceivedGifts(String userId) async {
    try {
      final snapshot = await _db
          .collection('gifts')
          .where('recipientId', isEqualTo: userId)
          .where('isReceived', isEqualTo: false)
          .orderBy('sentAt', descending: true)
          .get();

      return snapshot.docs.map((doc) => GiftLog.fromFirestore(doc)).toList();
    } catch (e) {
      print('Lỗi khi lấy quà tặng: $e');
      return [];
    }
  }



// ============ NOTIFICATION OPERATIONS ============

  /// Gửi thông báo thách đấu
  Future<void> _sendChallengeNotification(
      String userId,
      String message,
      String type,
      String challengeId,
      ) async {
    try {
      await _db
          .collection('users')
          .doc(userId)
          .collection('notifications')
          .add({
        'message': message,
        'type': type,
        'referenceId': challengeId,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Lỗi khi gửi thông báo: $e');
    }
  }

  /// Gửi thông báo chung
  Future<void> _sendNotification(
      String userId,
      String message,
      String type,
      String referenceId,
      ) async {
    try {
      await _db
          .collection('users')
          .doc(userId)
          .collection('notifications')
          .add({
        'message': message,
        'type': type,
        'referenceId': referenceId,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Lỗi khi gửi thông báo: $e');
    }
  }

  /// Lấy danh sách thông báo của user
  Future<List<Map<String, dynamic>>> getUserNotifications(String userId) async {
    try {
      final snapshot = await _db
          .collection('users')
          .doc(userId)
          .collection('notifications')
          .orderBy('createdAt', descending: true)
          .limit(50)
          .get();

      return snapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      print('Lỗi khi lấy thông báo: $e');
      return [];
    }
  }

  /// Đánh dấu thông báo đã đọc
  Future<void> markNotificationAsRead(String userId, String notificationId) async {
    try {
      await _db
          .collection('users')
          .doc(userId)
          .collection('notifications')
          .doc(notificationId)
          .update({'isRead': true});
    } catch (e) {
      print('Lỗi khi đánh dấu thông báo: $e');
    }
  }



  Future<String> uploadProfileImage(String userId, File imageFile) async {
    try {
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('profile_images')
          .child('$userId.jpg');

      await storageRef.putFile(imageFile);
      final downloadUrl = await storageRef.getDownloadURL();
      return downloadUrl;
    } catch (e) {
      print('❌ Lỗi upload ảnh: $e');
      throw Exception('Không thể upload ảnh: $e');
    }
  }



}
