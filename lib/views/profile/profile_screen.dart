import 'package:flutter/material.dart';
import 'package:habit_tracker/views/profile/wiget/avatar_widget.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../viewmodels/profile_viewmodel.dart';
import '../../viewmodels/badge_viewmodel.dart';
import '../../widgets/loading_widget.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProfileViewModel>().loadProfile();
      context.read<BadgeViewModel>().loadUserBadges();
    });


  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hồ Sơ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        automaticallyImplyLeading: false,
        actions: [
          // ✅ NÚT CHỈNH SỬA HỒ SƠ
          IconButton(
            icon: const Icon(Icons.edit, color: Colors.blue),
            onPressed: () {
              final userProfile = context.read<ProfileViewModel>().userProfile;
              if (userProfile != null) {
                Navigator.pushNamed(
                  context,
                  '/edit-profile',
                  arguments: userProfile,
                ).then((_) {
                  context.read<ProfileViewModel>().loadProfile();
                });
              }
            },
            tooltip: 'Chỉnh sửa hồ sơ',
          ),
          // NÚT HUY HIỆU
          IconButton(
            icon: const Icon(Icons.emoji_events, color: Colors.amber),
            onPressed: () {
              Navigator.pushNamed(context, '/badges');
            },
            tooltip: 'Huy hiệu',
          ),
          // NÚT THÁCH ĐẤU
          IconButton(
            icon: const Icon(Icons.sports_martial_arts, color: Colors.red),
            onPressed: () {
              Navigator.pushNamed(context, '/challenges');
            },
            tooltip: 'Thách đấu',
          ),
          // NÚT TÚI ĐỒ
          IconButton(
            icon: const Icon(Icons.backpack, size: 40, color: Colors.amber),
            onPressed: () {
              Navigator.pushNamed(context, '/inventory');
            },
            tooltip: 'Xem túi đồ',
          ),
          // NÚT ĐĂNG XUẤT
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.red),
            onPressed: () => _showLogoutDialog(context),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => context.read<ProfileViewModel>().refreshProfile(),
        child: Consumer<ProfileViewModel>(
          builder: (context, viewModel, child) {
            if (viewModel.isLoading && viewModel.userProfile == null) {
              return const LoadingWidget(message: 'Đang tải hồ sơ...');
            }

            final user = viewModel.userProfile;
            if (user == null) {
              return const Center(child: Text('Không có dữ liệu hồ sơ'));
            }

            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                children: [
                  const SizedBox(height: 20),

                  // Tiêu đề hồ sơ
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      AvatarWidget(
                        photoUrl: user.photoUrl,
                        displayName: user.displayName ?? 'Người dùng',
                        radius: 50,
                        onTap: () {
                          final userProfile = context.read<ProfileViewModel>().userProfile;
                          if (userProfile != null) {
                            Navigator.pushNamed(
                              context,
                              '/edit-profile',
                              arguments: userProfile,
                            ).then((_) {
                              context.read<ProfileViewModel>().loadProfile();
                            });
                          }
                        },
                      ),
                      // Badge nhỏ trên avatar
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.blue,
                          borderRadius: BorderRadius.circular(50),
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.camera_alt,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    user.displayName ?? 'Người dùng',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    user.email,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 8),
                  // ✅ Thông báo trạng thái hoàn thành
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      viewModel.completionStatusMessage,
                      style: const TextStyle(
                        color: Colors.green,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Thẻ thống kê
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        _buildStatCard(
                          context,
                          'Tổng điểm',
                          user.totalPoints.toString(),
                          Icons.stars,
                          Colors.amber,
                        ),
                        const SizedBox(width: 12),
                        _buildStatCard(
                          context,
                          'Chuỗi hiện tại',
                          '${user.currentStreak} ngày',
                          Icons.local_fire_department,
                          Colors.orange,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        _buildStatCard(
                          context,
                          'Chuỗi dài nhất',
                          '${user.longestStreak} ngày',
                          Icons.emoji_events,
                          Colors.purple,
                        ),
                        const SizedBox(width: 12),
                        _buildStatCard(
                          context,
                          'Cấp độ',
                          viewModel.treeLevelDescription,
                          Icons.eco,
                          Colors.green,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ✅ Thẻ tiến độ hôm nay
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Card(
                      color: Colors.blue.shade50,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.today,
                                  color: Colors.blue[700],
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'Tiến độ hôm nay',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${viewModel.todayCheckins} / ${viewModel.totalHabits} thói quen',
                                  style: const TextStyle(fontSize: 16),
                                ),
                                Text(
                                  '${viewModel.todayCompletionRate.toStringAsFixed(0)}%',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue[700],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: viewModel.todayCompletionRate / 100,
                                minHeight: 10,
                                backgroundColor: Colors.grey[300],
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.blue[700]!,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Thẻ tiến độ cây
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Tiến độ phát triển',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    color: Colors.green.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Center(
                                    child: Text(
                                      ['🌰', '🌱', '🌿', '🌳', '🌲'][user.treeLevel],
                                      style: const TextStyle(fontSize: 36),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        viewModel.treeLevelDescription,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: LinearProgressIndicator(
                                          value: viewModel.progressToNextLevel,
                                          minHeight: 8,
                                          backgroundColor: Colors.grey[200],
                                          valueColor: const AlwaysStoppedAnimation<Color>(
                                            Colors.green,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        user.treeLevel < 4
                                            ? '${viewModel.pointsToNextLevel} điểm để lên cấp ${user.treeLevel + 1}'
                                            : 'Đạt cấp tối đa! 🎉',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Thống kê
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Thống kê',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildStatRow(
                              'Thói quen đang hoạt động',
                              viewModel.totalHabits.toString(),
                              Icons.list_alt,
                            ),
                            const Divider(height: 24),
                            _buildStatRow(
                              'Tổng số Check-ins',
                              viewModel.totalCheckins.toString(),
                              Icons.check_circle_outline,
                            ),
                            const Divider(height: 24),
                            _buildStatRow(
                              'Tỷ lệ hoàn thành tổng',
                              '${viewModel.completionRate.toStringAsFixed(1)}%',
                              Icons.trending_up,
                            ),
                            const Divider(height: 24),
                            _buildStatRow(
                              'Trung bình hàng tuần',
                              '${viewModel.weeklyCompletionRate.toStringAsFixed(1)}%',
                              Icons.calendar_view_week,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 100),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildStatCard(
      BuildContext context,
      String label,
      String value,
      IconData icon,
      Color color,
      ) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(icon, color: color, size: 32),
              const SizedBox(height: 12),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatRow(String label, String value, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: Colors.grey[600]),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 16),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Đăng xuất'),
        content: const Text('Bạn có chắc chắn muốn đăng xuất không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () async {
              await context.read<AuthViewModel>().signOut();
              if (context.mounted) {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  '/login',
                      (route) => false,
                );
              }
            },
            child: const Text(
              'Đăng xuất',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }
}