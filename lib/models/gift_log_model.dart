import 'package:cloud_firestore/cloud_firestore.dart';

class GiftLog {
  final String id;
  final String senderId;
  final String recipientId;
  final String itemId;
  final int quantity;
  final String message;
  final DateTime sentAt;
  final bool isReceived;

  GiftLog({
    required this.id,
    required this.senderId,
    required this.recipientId,
    required this.itemId,
    required this.quantity,
    required this.message,
    required this.sentAt,
    required this.isReceived,
  });

  factory GiftLog.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return GiftLog(
      id: doc.id,
      senderId: data['senderId'] ?? '',
      recipientId: data['recipientId'] ?? '',
      itemId: data['itemId'] ?? '',
      quantity: data['quantity'] ?? 0,
      message: data['message'] ?? '',
      sentAt: data['sentAt'] != null
          ? (data['sentAt'] as Timestamp).toDate()
          : DateTime.now(),
      isReceived: data['isReceived'] ?? false,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'senderId': senderId,
      'recipientId': recipientId,
      'itemId': itemId,
      'quantity': quantity,
      'message': message,
      'sentAt': Timestamp.fromDate(sentAt),
      'isReceived': isReceived,
    };
  }
}
