class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.isMine,
    required this.timeLabel,
    this.text,
    this.attachmentName,
    this.createdAt,
    this.senderName,
  });

  final String id;
  final bool isMine;
  final String timeLabel;
  final String? text;
  final String? attachmentName;
  final DateTime? createdAt;
  final String? senderName;

  factory ChatMessage.fromJson(Map<String, dynamic> json, String currentUserId) {
    final senderId = (json['senderId'] ?? '').toString();
    final rawDate = json['createdAt'] ?? json['created_at'];
    final parsedDate = rawDate == null ? null : DateTime.tryParse(rawDate.toString());
    final date = parsedDate?.toLocal() ?? DateTime.now();
    final time = '${date.hour % 12 == 0 ? 12 : date.hour % 12}:${date.minute.toString().padLeft(2, '0')} ${date.hour >= 12 ? 'PM' : 'AM'}';
    return ChatMessage(
      id: (json['messageId'] ?? json['id'] ?? '').toString().isNotEmpty
          ? (json['messageId'] ?? json['id']).toString()
          : 'local-${date.microsecondsSinceEpoch}-${senderId.hashCode}',
      isMine: senderId == currentUserId,
      timeLabel: time,
      text: (json['message'] ?? json['text'])?.toString(),
      createdAt: date,
      senderName: (json['senderName'] ?? json['sender_name'])?.toString(),
    );
  }
}
