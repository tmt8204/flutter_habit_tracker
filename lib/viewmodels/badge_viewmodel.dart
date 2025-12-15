import 'package:flutter/material.dart';
import 'package:habit_tracker/models/badge_modal.dart' as badge;
import 'package:habit_tracker/models/user_model.dart';
import 'package:habit_tracker/services/auth_service.dart';
import 'package:habit_tracker/services/firestore_service.dart';

class BadgeViewModel extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();
  final AuthService _authService = AuthService();

  List<badge.Badge> _badges = [];
  bool _isLoading = false;

  List<badge.Badge> get badges => _badges;
  List<badge.Badge> get unlockedBadges => _badges.where((b) => b.isUnlocked).toList();
  bool get isLoading => _isLoading;

  Future<void> loadUserBadges() async {
    final userId = _authService.currentUser?.uid;
    if (userId == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      _badges = await _firestoreService.getUserBadges(userId);

      // ✅ Nếu user chưa có badge, tự động tạo
      if (_badges.isEmpty) {
        print('🔄 Không tìm thấy badge, đang tạo mới...');
        await _firestoreService.initializeUserBadges(userId);
        _badges = await _firestoreService.getUserBadges(userId);
        print('✅ Đã tạo ${_badges.length} badge cho user: $userId');
      }
    } catch (e) {
      print('Error loading badges: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  // gọi khi user đăng ký lần đầu
  Future<void> initializeBadgesForNewUser(String userId) async {
    try {
      print('Đang khởi tạo badge cho user mới: $userId');
      await _firestoreService.initializeUserBadges(userId);
      print(' Đã khởi tạo xong badge');
    } catch (e) {
      print(' Lỗi khi khởi tạo badge: $e');
    }
  }

  Future<void> checkAndUnlockBadges(UserModel user, int todayCheckins, int totalHabits) async {
    final userId = user.id;
    final badgesToUnlock = <String>[];

    // Kiểm tra Streak badges
    if (user.currentStreak == 7) badgesToUnlock.add('streak_7');
    if (user.currentStreak == 30) badgesToUnlock.add('streak_30');
    if (user.currentStreak == 100) badgesToUnlock.add('streak_100');

    // Kiểm tra Points badges
    if (user.totalPoints >= 100) badgesToUnlock.add('points_100');
    if (user.totalPoints >= 500) badgesToUnlock.add('points_500');
    if (user.totalPoints >= 1000) badgesToUnlock.add('points_1000');

    // Kiểm tra Perfect Day badge
    if (todayCheckins == totalHabits && totalHabits > 0) {
      badgesToUnlock.add('perfect_day');
    }

    // Unlock badges
    for (var badgeId in badgesToUnlock) {
      await _firestoreService.unlockBadge(userId, badgeId);
    }

    await loadUserBadges();
  }

  // Huy hiệu mặc định
  static List<Map<String, dynamic>> getDefaultBadges() {
    return [
      {
        'id': 'streak_7',
        'name': 'Tuần Vàng',
        'description': 'Giữ chuỗi 7 ngày liên tiếp',
        'icon': '🔥',
        'type': 'streak',
        'requirement': 7,
      },
      {
        'id': 'streak_30',
        'name': 'Tháng Chiến Sĩ',
        'description': 'Giữ chuỗi 30 ngày liên tiếp',
        'icon': '⚡',
        'type': 'streak',
        'requirement': 30,
      },
      {
        'id': 'streak_100',
        'name': 'Huyền Thoại',
        'description': 'Giữ chuỗi 100 ngày liên tiếp',
        'icon': '👑',
        'type': 'streak',
        'requirement': 100,
      },
      {
        'id': 'streak_365',
        'name': 'Chuỗi 1 năm',
        'description': 'Giữ chuỗi 365 ngày liên tiếp',
        'icon': '🌈',
        'type': 'streak',
        'requirement': 365,
      },
      {
        'id': 'streak_1000',
        'name': 'Chuỗi 1000 ngày',
        'description': 'Giữ chuỗi 1000 ngày liên tiếp',
        'icon': '💎',
        'type': 'streak',
        'requirement': 1000,
      },
      {
        'id': 'points_100',
        'name': 'Người Bắt Đầu',
        'description': 'Đạt 100 điểm',
        'icon': '🌱',
        'type': 'points',
        'requirement': 100,
      },
      {
        'id': 'points_500',
        'name': 'Bậc Thầy',
        'description': 'Đạt 500 điểm',
        'icon': '🌳',
        'type': 'points',
        'requirement': 500,
      },
      {
        'id': 'points_1000',
        'name': 'Đỉnh Cao',
        'description': 'Đạt 1000 điểm',
        'icon': '🏔️',
        'type': 'points',
        'requirement': 1000,
      },
      {
        'id': 'points_5000',
        'name': '5000 Điểm',
        'description': 'Đạt 5000 điểm',
        'icon': '⭐',
        'type': 'points',
        'requirement': 5000,
      },
      {
        'id': 'points_10000',
        'name': '10000 Điểm',
        'description': 'Đạt 10000 điểm',
        'icon': '✨',
        'type': 'points',
        'requirement': 10000,
      },
      {
        'id': 'perfect_day',
        'name': 'Ngày Hoàn Hảo',
        'description': 'Hoàn thành tất cả thói quen trong 1 ngày',
        'icon': '🎯',
        'type': 'checkins',
        'requirement': 1,
      },
      {
        'id': 'leaderboard_top10',
        'name': 'Top 10 Bảng Xếp Hạng',
        'description': 'Xếp hạng trong top 10',
        'icon': '🥇',
        'type': 'leaderboard',
        'requirement': 10,
      },
    ];
  }
}