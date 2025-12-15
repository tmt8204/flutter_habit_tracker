import 'package:flutter/material.dart';
import 'package:habit_tracker/models/challenge_model.dart';
import 'package:habit_tracker/models/user_model.dart';
import 'package:habit_tracker/services/auth_service.dart';
import 'package:habit_tracker/services/firestore_service.dart';

class ChallengeViewModel extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();
  final AuthService _authService = AuthService();

  List<Challenge> _challenges = [];
  bool _isLoading = false;
  String? _errorMessage;

  List<Challenge> get challenges => _challenges;
  bool get isLoading => _isLoading;

  Future<void> createChallenge(
      String opponentId,
      int durationDays,
      int betPoints,
      UserModel currentUser,
      ) async {
    _isLoading = true;
    notifyListeners();

    try {
      final startDate = DateTime.now();
      final endDate = startDate.add(Duration(days: durationDays));

      final challenge = Challenge(
        id: '',
        initiatorId: currentUser.id,
        opponentId: opponentId,
        startDate: startDate,
        endDate: endDate,
        durationDays: durationDays,
        initiatorBetPoints: betPoints,
        opponentBetPoints: betPoints,
        status: 'pending',
        initiatorStreakAtStart: currentUser.currentStreak,
        opponentStreakAtStart: 0,
        winnerType: '',
      );

      await _firestoreService.createChallenge(challenge);
      await loadUserChallenges();
    } catch (e) {
      _errorMessage = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> acceptChallenge(String challengeId, UserModel user) async {
    try {
      await _firestoreService.updateChallengeStatus(
        challengeId,
        'accepted',
        user.currentStreak,
      );
      await loadUserChallenges();
    } catch (e) {
      _errorMessage = e.toString();
    }
    notifyListeners();
  }

  Future<void> rejectChallenge(String challengeId) async {
    try {
      await _firestoreService.updateChallengeStatus(challengeId, 'rejected', 0);
      await loadUserChallenges();
    } catch (e) {
      _errorMessage = e.toString();
    }
    notifyListeners();
  }

  Future<void> loadUserChallenges() async {
    final userId = _authService.currentUser?.uid;
    if (userId == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      _challenges = await _firestoreService.getUserChallenges(userId);
    } catch (e) {
      _errorMessage = e.toString();
    }

    _isLoading = false;
    notifyListeners();
  }

  int getOpponentStreakAtStart(Challenge challenge, String userId) {
    return userId == challenge.initiatorId
        ? challenge.opponentStreakAtStart
        : challenge.initiatorStreakAtStart;
  }

  int getBetPointsForUser(Challenge challenge, String userId) {
    return userId == challenge.initiatorId
        ? challenge.initiatorBetPoints
        : challenge.opponentBetPoints;
  }
}
