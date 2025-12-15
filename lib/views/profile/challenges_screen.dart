import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:habit_tracker/models/challenge_model.dart';
import 'package:habit_tracker/viewmodels/challenge_viewmodel.dart';
import 'package:habit_tracker/viewmodels/profile_viewmodel.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

// ==================== CHALLENGES SCREEN ====================
class ChallengesScreen extends StatefulWidget {
  const ChallengesScreen({super.key});

  @override
  State<ChallengesScreen> createState() => _ChallengesScreenState();
}

class _ChallengesScreenState extends State<ChallengesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ChallengeViewModel>().loadUserChallenges();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Thách Đấu'),
        automaticallyImplyLeading: true,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Chờ xử lý'),
            Tab(text: 'Đang diễn ra'),
            Tab(text: 'Lịch sử'),
          ],
        ),
      ),
      body: Consumer<ChallengeViewModel>(
        builder: (context, challengeVM, child) {
          if (challengeVM.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          final pendingChallenges = challengeVM.challenges
              .where((c) => c.status == 'pending')
              .toList();
          final activeChallenges = challengeVM.challenges
              .where((c) => c.status == 'accepted')
              .toList();
          final completedChallenges = challengeVM.challenges
              .where((c) => c.status == 'completed' || c.status == 'rejected')
              .toList();

          return TabBarView(
            controller: _tabController,
            children: [
              // Tab 1: Chờ xử lý
              _buildPendingTab(context, pendingChallenges, challengeVM),

              // Tab 2: Đang diễn ra
              _buildActiveTab(context, activeChallenges, challengeVM),

              // Tab 3: Lịch sử
              _buildHistoryTab(context, completedChallenges),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          _showSelectFriendDialog(context);
        },
        backgroundColor: Colors.blue,
        child: const Icon(Icons.add),
      ),
    );
  }

  // ==================== CHỌN BẠN BÈ ĐỂ THÁCH ĐẤU ====================
  void _showSelectFriendDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chọn bạn bè để thách đấu'),
        content: SizedBox(
          width: double.maxFinite,
          child: StreamBuilder<DocumentSnapshot>(
            stream: _firestore
                .collection('users')
                .doc(_auth.currentUser!.uid)
                .snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final userData =
              snapshot.data!.data() as Map<String, dynamic>?;
              final friends =
                  (userData?['friends'] as List<dynamic>?) ?? [];

              if (friends.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.people_outline,
                          size: 64, color: Colors.grey[300]),
                      const SizedBox(height: 16),
                      const Text('Bạn chưa có bạn bè nào'),
                    ],
                  ),
                );
              }

              return ListView.builder(
                shrinkWrap: true,
                itemCount: friends.length,
                itemBuilder: (context, index) {
                  return FutureBuilder<DocumentSnapshot>(
                    future: _firestore
                        .collection('users')
                        .doc(friends[index])
                        .get(),
                    builder: (context, userSnapshot) {
                      if (!userSnapshot.hasData) {
                        return const ListTile(title: Text('Đang tải...'));
                      }

                      final friendData =
                      userSnapshot.data!.data()
                      as Map<String, dynamic>;
                      final friendId = friends[index];
                      final displayName =
                          friendData['displayName'] ?? 'Không tên';
                      final currentStreak =
                          friendData['currentStreak'] ?? 0;

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.green[200],
                          backgroundImage:
                          friendData['photoUrl'] != null
                              ? NetworkImage(
                              friendData['photoUrl'])
                              : null,
                          child:
                          friendData['photoUrl'] == null
                              ? Text(
                            displayName[0]
                                .toUpperCase(),
                            style: const TextStyle(
                              fontWeight:
                              FontWeight.bold,
                            ),
                          )
                              : null,
                        ),
                        title: Text(displayName),
                        subtitle: Text(
                          'Chuỗi hiện tại: $currentStreak ngày',
                        ),
                        trailing: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(context);
                            _showCreateChallengeDialog(
                              context,
                              friendId,
                              displayName,
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                          ),
                          child: const Text('Chọn'),
                        ),
                      );
                    },
                  );
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  // ==================== TẠO THÁCH ĐẤU ====================
  void _showCreateChallengeDialog(
      BuildContext context,
      String opponentId,
      String opponentName,
      ) {
    int selectedDays = 3;
    int betPoints = 50;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text('Thách đấu với $opponentName'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Nội dung thách đấu:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '🎯 Người nào giữ được chuỗi streak dài hơn trong khoảng thời gian được chọn sẽ là người thắng.',
                          style: TextStyle(fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Chọn thời gian:',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [3, 5, 7, 10].map((days) {
                      return ChoiceChip(
                        label: Text('$days ngày'),
                        selected: selectedDays == days,
                        selectedColor: Colors.blue,
                        onSelected: (selected) {
                          setState(() => selectedDays = days);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Cược điểm:',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Slider(
                    value: betPoints.toDouble(),
                    min: 10,
                    max: 500,
                    divisions: 49,
                    label: '$betPoints điểm',
                    onChanged: (value) {
                      setState(() => betPoints = value.toInt());
                    },
                  ),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber[50],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info, color: Colors.amber[700]),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Nếu thắng: +${(betPoints * 2.5).toInt()} điểm',
                            style: TextStyle(
                              color: Colors.amber[900],
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Hủy'),
              ),
              ElevatedButton(
                onPressed: () {
                  _createChallenge(
                    context,
                    opponentId,
                    opponentName,
                    selectedDays,
                    betPoints,
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                ),
                child: const Text('Gửi thách đấu'),
              ),
            ],
          );
        },
      ),
    );
  }

  // ==================== TẠO THÁCH ĐẤU TRONG FIRESTORE ====================
  Future<void> _createChallenge(
      BuildContext context,
      String opponentId,
      String opponentName,
      int durationDays,
      int betPoints,
      ) async {
    try {
      final currentUser = context.read<ProfileViewModel>().userProfile;
      if (currentUser == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không thể tải thông tin người dùng')),
        );
        return;
      }

      final challenge = Challenge(
        id: _firestore.collection('challenges').doc().id,
        initiatorId: currentUser.id,
        opponentId: opponentId,
        startDate: DateTime.now(),
        endDate: DateTime.now().add(Duration(days: durationDays)),
        durationDays: durationDays,
        initiatorBetPoints: betPoints,
        opponentBetPoints: betPoints,
        status: 'pending',
        initiatorStreakAtStart: currentUser.currentStreak,
        opponentStreakAtStart: 0,
        winnerType: '',
      );

      await context.read<ChallengeViewModel>().createChallenge(
        opponentId,
        durationDays,
        betPoints,
        currentUser,
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ Đã gửi thách đấu đến $opponentName!',
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );

        // Refresh challenges list
        await context.read<ChallengeViewModel>().loadUserChallenges();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ==================== BUILD PENDING TAB ====================
  Widget _buildPendingTab(BuildContext context, List<Challenge> challenges,
      ChallengeViewModel challengeVM) {
    if (challenges.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            const Text('Không có thách đấu nào chờ xử lý'),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: challenges.length,
      itemBuilder: (context, index) {
        final challenge = challenges[index];
        final currentUserId = _auth.currentUser!.uid;

        // --- SỬA LOGIC LẤY TÊN ---
        // Xác định ID của "người kia" dựa trên vai trò của mình
        final targetUserId = (challenge.initiatorId == currentUserId)
            ? challenge.opponentId // Nếu mình gửi -> Lấy tên đối thủ
            : challenge.initiatorId; // Nếu mình nhận -> Lấy tên người gửi

        return FutureBuilder<DocumentSnapshot>(
          future: _firestore.collection('users').doc(targetUserId).get(),
          builder: (context, userSnapshot) {
            if (!userSnapshot.hasData) {
              return const SizedBox.shrink(); // Hoặc loading nhỏ
            }

            final userData = userSnapshot.data!.data() as Map<String, dynamic>;
            final otherUserName = userData['displayName'] ?? 'Không tên';

            return _buildPendingChallengeCard(
              context,
              challenge,
              otherUserName, // Truyền tên người kia vào
              challengeVM,
            );
          },
        );
      },
    );
  }

  Widget _buildPendingChallengeCard(
      BuildContext context,
      Challenge challenge,
      String otherUserName, // Tên người hiển thị
      ChallengeViewModel challengeVM,
      ) {
    final currentUserId = _auth.currentUser?.uid;
    // Kiểm tra: Mình có phải là người nhận thách đấu không?
    final amIOpponent = currentUserId == challenge.opponentId;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.flash_on, color: Colors.amber[600]),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    // Hiển thị tiêu đề thông minh hơn
                    amIOpponent
                        ? 'Lời thách đấu từ $otherUserName'
                        : 'Bạn đã thách đấu $otherUserName',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Thời gian: ${challenge.durationDays} ngày',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Cược: ${challenge.initiatorBetPoints} điểm x2.5 = ${(challenge.initiatorBetPoints * 2.5).toInt()} nếu thắng',
                    style: TextStyle(
                      color: Colors.amber[700],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Nội dung: Giữ chuỗi streak dài nhất',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // --- LOGIC QUAN TRỌNG NHẤT: ẨN/HIỆN NÚT BẤM ---
            if (amIOpponent) ...[
              // Nếu mình là người NHẬN -> Hiện nút Chấp nhận/Từ chối
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        challengeVM.rejectChallenge(challenge.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Đã từ chối thách đấu'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red[100],
                        foregroundColor: Colors.red[700],
                      ),
                      child: const Text('Từ chối'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        final currentUser =
                            context.read<ProfileViewModel>().userProfile;
                        if (currentUser != null) {
                          challengeVM.acceptChallenge(
                            challenge.id,
                            currentUser,
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Đã chấp nhận thách đấu!'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                      ),
                      child: const Text('Chấp nhận'),
                    ),
                  ),
                ],
              ),
            ] else ...[
              // Nếu mình là người GỬI -> Hiện thông báo chờ
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.hourglass_empty, size: 16, color: Colors.grey),
                    SizedBox(width: 8),
                    Text(
                      'Đang chờ đối thủ phản hồi...',
                      style: TextStyle(
                        color: Colors.grey,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ==================== BUILD ACTIVE TAB ====================
  Widget _buildActiveTab(BuildContext context, List<Challenge> challenges,
      ChallengeViewModel challengeVM) {
    if (challenges.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.sports_esports, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            const Text('Không có thách đấu nào đang diễn ra'),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: challenges.length,
      itemBuilder: (context, index) {
        final challenge = challenges[index];
        final daysRemaining =
            challenge.endDate.difference(DateTime.now()).inDays;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.flash_on, color: Colors.amber[600]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Thách đấu: Giữ streak dài nhất',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.orange[100],
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '$daysRemaining ngày còn lại',
                        style: TextStyle(
                          color: Colors.orange[700],
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber[50],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.emoji_events, color: Colors.amber[600]),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Cược: ${challenge.initiatorBetPoints} điểm x2.5 = ${(challenge.initiatorBetPoints * 2.5).toInt()} nếu thắng',
                          style: TextStyle(
                            color: Colors.amber[900],
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==================== BUILD HISTORY TAB ====================
  Widget _buildHistoryTab(BuildContext context, List<Challenge> challenges) {
    if (challenges.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history, size: 64, color: Colors.grey[300]),
            const SizedBox(height: 16),
            const Text('Không có lịch sử thách đấu nào'),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: challenges.length,
      itemBuilder: (context, index) {
        final challenge = challenges[index];
        final isWon = challenge.winnerType == 'initiator';
        final isLost = challenge.winnerType == 'opponent';

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Thách đấu: Giữ streak dài nhất',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isWon
                            ? Colors.green[100]
                            : isLost
                            ? Colors.red[100]
                            : Colors.grey[100],
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isWon ? '🏆 Thắng' : isLost ? '❌ Thua' : '🤝 Hòa',
                        style: TextStyle(
                          color: isWon
                              ? Colors.green[700]
                              : isLost
                              ? Colors.red[700]
                              : Colors.grey[700],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Ngày kết thúc: ${DateFormat('dd/MM/yyyy').format(challenge.endDate)}',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey[600],
                  ),
                ),
                if (isWon)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green[50],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.emoji_events,
                              color: Colors.green[600]),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Bạn đã nhận +${(challenge.initiatorBetPoints * 2.5).toInt()} điểm',
                              style: TextStyle(
                                color: Colors.green[700],
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}