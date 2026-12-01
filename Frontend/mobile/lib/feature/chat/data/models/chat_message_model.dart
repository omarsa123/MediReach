class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.isMine,
    required this.timeLabel,
    this.text,
    this.attachmentName,
  });

  final String id;
  final bool isMine; // true = رسالتي أنا (المستخدم الحالي)
  final String timeLabel;
  final String? text;
  final String? attachmentName; // اسم الملف لو الرسالة مرفق

  /// داتا تجريبية، هتتبدل بالرسايل من الـ API (أو socket) بعد الربط
  static const sample = [
    ChatMessage(
      id: '1',
      isMine: false,
      timeLabel: '10:02 AM',
      text: 'Hello Ahmed, how are you feeling today?',
    ),
    ChatMessage(
      id: '2',
      isMine: true,
      timeLabel: '10:03 AM',
      text: 'Hi doctor, I still get chest discomfort sometimes.',
    ),
    ChatMessage(
      id: '3',
      isMine: true,
      timeLabel: '10:03 AM',
      attachmentName: 'Blood test results.pdf',
    ),
    ChatMessage(
      id: '4',
      isMine: false,
      timeLabel: '10:05 AM',
      text: 'Thanks, I’ll review the results before our video call.',
    ),
  ];
}