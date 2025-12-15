import 'package:flutter/material.dart';
import 'package:habit_tracker/models/shop_modal.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/shop_viewmodel.dart';
import '../../widgets/loading_widget.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  @override
  void initState() {
    super.initState();
    // Load dữ liệu khi screen được mở
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ShopViewModel>().loadUserData();
      context.read<ShopViewModel>().loadShopItems();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Túi Đồ', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        actions: [
          Consumer<ShopViewModel>(
            builder: (context, viewModel, child) {
              final giftCount = viewModel.pendingGifts.length;
              return Stack(
                children: [
                  IconButton(
                    icon: const Icon(Icons.card_giftcard, size: 28),
                    onPressed: () => _showGiftBoxDialog(context, viewModel),
                  ),
                  if (giftCount > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          '$giftCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                ],
              );
            },
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: Consumer<ShopViewModel>(
        builder: (context, viewModel, child) {
          if (viewModel.isLoading) {
            return const LoadingWidget();
          }

          final user = viewModel.user;
          if (user == null) {
            return const Center(child: Text('Không thể tải dữ liệu'));
          }

          final inventory = user.inventory;
          if (inventory.isEmpty) {
            return const Center(child: Text('Túi đồ trống! Hãy mua vật phẩm từ cửa hàng.'));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: inventory.length,
            itemBuilder: (context, index) {
              final itemId = inventory.keys.elementAt(index);
              final quantity = inventory[itemId]!;
              final shopItem = viewModel.shopItems.firstWhere(
                    (item) => item.id == itemId,
                orElse: () => ShopItem(
                  id: itemId,
                  name: 'Unknown Item',
                  description: '',
                  icon: '❓',
                  cost: 0,
                  effectType: '',
                  effectValue: 0,
                  quantity: 0,
                ),
              );

              bool isUsable = true;
              String? unusableReason;
              if (shopItem.effectType.startsWith('cure_')) {
                final diseaseType = shopItem.effectType.replaceFirst('cure_', '');
                if (!user.diseases.contains(diseaseType)) {
                  isUsable = false;
                  unusableReason = 'Cây không bị bệnh ${{
                    'pest': 'Sâu bệnh',
                    'drought': 'Hạn hán',
                    'fungus': 'Nấm mốc',
                  }[diseaseType] ?? diseaseType}!';
                }
              }

              return Card(
                elevation: 2,
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: Text(shopItem.icon, style: const TextStyle(fontSize: 24)),
                  title: Text(shopItem.name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Số lượng: $quantity'),
                      if (!isUsable && unusableReason != null)
                        Text(
                          unusableReason,
                          style: TextStyle(color: Colors.red[600], fontSize: 12),
                        ),
                    ],
                  ),
                  trailing: ElevatedButton(
                    onPressed: (quantity > 0 && isUsable)
                        ? () async {
                      final success = await viewModel.useItem(
                        itemId,
                        shopItem.effectType,
                        shopItem.effectValue,
                      );
                      if (success) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Đã sử dụng ${shopItem.name}!'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(viewModel.errorMessage ?? 'Lỗi khi sử dụng vật phẩm'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: (quantity > 0 && isUsable) ? Colors.green : Colors.grey,
                    ),
                    child: const Text('Sử dụng'),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

void _showGiftBoxDialog(BuildContext context, ShopViewModel viewModel) {
  final parentContext = context;
  showModalBottomSheet(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return Container(
        padding: const EdgeInsets.all(16),
        height: 500,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Hộp Quà Của Bạn 🎁',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (viewModel.pendingGifts.isEmpty)
              const Expanded(
                child: Center(
                  child: Text('Hiện không có quà nào chờ nhận.'),
                ),
              )
            else
              Expanded(
                child: ListView.builder(
                  itemCount: viewModel.pendingGifts.length,
                  itemBuilder: (context, index) {
                    final gift = viewModel.pendingGifts[index];
                    final itemInfo = viewModel.shopItems.firstWhere(
                            (i) => i.id == gift.itemId,
                        orElse: () => ShopItem(id: '', name: gift.itemId, icon: '📦', description: '', cost: 0, effectType: '', effectValue: 0, quantity: 0)
                    );

                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      color: Colors.pink[50],
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: Colors.white,
                                  child: Text(itemInfo.icon),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Bạn nhận được ${gift.quantity}x ${itemInfo.name}',
                                        style: const TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                      Text(
                                        '"${gift.message}"',
                                        style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey[700]),
                                      ),
                                      Text(
                                        DateFormat('dd/MM HH:mm').format(gift.sentAt),
                                        style: TextStyle(fontSize: 10, color: Colors.grey[500]),
                                      ),
                                    ],
                                  ),
                                ),
                                ElevatedButton(
                                  onPressed: () async {
                                    Navigator.pop(sheetContext);
                                    final success = await viewModel.openGift(gift.id);
                                    if (success) {
                                      ScaffoldMessenger.of(parentContext).showSnackBar(
                                        SnackBar(
                                          content: Text('Đã nhận ${gift.quantity} ${itemInfo.name} vào túi đồ!'),
                                          backgroundColor: Colors.green,
                                        ),
                                      );
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.pinkAccent,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                  ),
                                  child: const Text('Mở'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      );
    },
  );
}