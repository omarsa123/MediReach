class ConversationPreview {
  const ConversationPreview({
    required this.id,
    required this.name,
    required this.lastMessage,
    required this.timeLabel,
    this.imagePath,
    this.unreadCount = 0,
  });

  final String id;
  final String name; // اسم المريض للدكتور
  final String lastMessage;
  final String timeLabel;
  final String? imagePath;
  final int unreadCount;

  /// داتا تجريبية، هتتبدل بقايمة المحادثات من الـ API
  static const samples = [
    ConversationPreview(
        id: '1', name: 'Ahmed Mohamed', lastMessage: 'Thank you doctor, I will follow the plan.', timeLabel: '10:30 AM'),
    ConversationPreview(
        id: '2', name: 'Mona Hassan', lastMessage: 'Can we move the appointment to Thursday?', timeLabel: '9:15 AM'),
    ConversationPreview(
        id: '3', name: 'Omar Khaled', lastMessage: 'I uploaded my latest blood test.', timeLabel: 'Yesterday'),
    ConversationPreview(
        id: '4', name: 'Nour Ahmed', lastMessage: 'Feel free to reach out with any questions.', timeLabel: 'Yesterday'),
  ];
}
