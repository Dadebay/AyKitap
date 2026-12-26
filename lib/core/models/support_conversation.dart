class SupportMessage {
  const SupportMessage(
      {required this.id,
      required this.sender,
      required this.body,
      required this.createdAt});
  final int id;
  final String sender;
  final String body;
  final DateTime createdAt;
  bool get isUser => sender == 'user';
  factory SupportMessage.fromJson(Map<String, dynamic> json) => SupportMessage(
      id: json['id'] as int? ?? 0,
      sender: json['sender'] as String? ?? 'admin',
      body: json['body'] as String? ?? '',
      createdAt: DateTime.parse(json['created_at'] as String).toLocal());
}

class SupportConversation {
  const SupportConversation(
      {required this.id,
      required this.status,
      required this.createdAt,
      this.lastMessageAt,
      this.lastMessage,
      this.unreadCount = 0,
      this.messages = const []});
  final int id;
  final String status;
  final DateTime createdAt;
  final DateTime? lastMessageAt;
  final SupportMessage? lastMessage;
  final int unreadCount;
  final List<SupportMessage> messages;
  factory SupportConversation.fromJson(Map<String, dynamic> json) =>
      SupportConversation(
          id: json['id'] as int,
          status: json['status'] as String? ?? 'open',
          createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
          lastMessageAt:
              DateTime.tryParse(json['last_message_at'] as String? ?? '')
                  ?.toLocal(),
          lastMessage: json['last_message'] is Map
              ? SupportMessage.fromJson(
                  Map<String, dynamic>.from(json['last_message'] as Map))
              : null,
          unreadCount: json['unread_count'] as int? ?? 0,
          messages: (json['messages'] as List? ?? const [])
              .map((e) =>
                  SupportMessage.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList());
}
