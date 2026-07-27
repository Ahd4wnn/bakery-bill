enum NotificationKind { outOfStock, lowStock, expiringSoon, adminBroadcast }

NotificationKind _kindFromJson(String value) {
  switch (value) {
    case 'OUT_OF_STOCK':
      return NotificationKind.outOfStock;
    case 'LOW_STOCK':
      return NotificationKind.lowStock;
    case 'EXPIRING_SOON':
      return NotificationKind.expiringSoon;
    case 'ADMIN_BROADCAST':
      return NotificationKind.adminBroadcast;
    default:
      return NotificationKind.lowStock;
  }
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.message,
    required this.isRead,
    required this.createdAt,
  });

  final String id;
  final NotificationKind kind;
  final String message;
  final bool isRead;
  final DateTime createdAt;

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'] as String,
      kind: _kindFromJson(json['type'] as String),
      message: json['message'] as String,
      isRead: json['isRead'] as bool,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
