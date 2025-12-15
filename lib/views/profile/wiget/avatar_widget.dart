import 'dart:convert';

import 'package:flutter/material.dart';

// ✅ Helper function để xác định loại photoUrl
ImageProvider? _getAvatarImage(String? photoUrl) {
  if (photoUrl == null || photoUrl.isEmpty) {
    return null; // Trường hợp 1: Không có ảnh
  }

  // Kiểm tra xem có phải Base64 không
  // Base64 thường bắt đầu bằng "iVBORw0KGgo" (PNG) hoặc "/9j/" (JPG)
  if (photoUrl.startsWith('iVBORw0KGgo') ||
      photoUrl.startsWith('/9j/') ||
      (photoUrl.length > 100 && !photoUrl.startsWith('http'))) {
    try {
      // Trường hợp 3: Base64
      final bytes = base64Decode(photoUrl);
      return MemoryImage(bytes);
    } catch (e) {
      print('❌ Lỗi decode Base64: $e');
      return null;
    }
  }

  // Trường hợp 2: URL
  if (photoUrl.startsWith('http')) {
    return NetworkImage(photoUrl);
  }

  return null;
}
class AvatarWidget extends StatelessWidget {
  final String? photoUrl;
  final String displayName;
  final double radius;
  final VoidCallback? onTap;

  const AvatarWidget({
    required this.photoUrl,
    required this.displayName,
    this.radius = 50,
    this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final imageProvider = _getAvatarImage(photoUrl);

    return GestureDetector(
      onTap: onTap,
      child: Stack(
        alignment: Alignment.bottomRight,
        children: [
          CircleAvatar(
            radius: radius,
            backgroundColor: Colors.green,
            backgroundImage: imageProvider,
            // ✅ Trường hợp 1: Không có ảnh → Hiển thị chữ cái đầu
            child: imageProvider == null
                ? Text(
              displayName.isNotEmpty
                  ? displayName.substring(0, 1).toUpperCase()
                  : 'U',
              style: TextStyle(
                fontSize: radius * 0.64,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            )
                : null,
          ),
          // Badge edit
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
    );
  }
}