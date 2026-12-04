/// الرصيد والمعاملات. الباك اند مفيهوش endpoint للمدفوعات لسه، فدي داتا تجريبية.
class DoctorBalance {
  const DoctorBalance({required this.available, required this.changePercent});

  final double available;
  final double changePercent; // مقارنة بالشهر اللي فات

  static const sample = DoctorBalance(available: 2450, changePercent: 18.5);
}

class PaymentTransaction {
  const PaymentTransaction({
    required this.id,
    required this.title,
    required this.dateLabel,
    required this.amount,
    required this.isIncome,
  });

  final String id;
  final String title;
  final String dateLabel;
  final double amount;
  final bool isIncome;

  static const samples = [
    PaymentTransaction(
        id: '1', title: 'Consultation payment', dateLabel: 'Today, 10:30 AM', amount: 50, isIncome: true),
    PaymentTransaction(
        id: '2', title: 'Consultation payment', dateLabel: 'Today, 09:30 AM', amount: 75, isIncome: true),
    PaymentTransaction(
        id: '3', title: 'Bank withdrawal', dateLabel: '22 Jun 2026', amount: 500, isIncome: false),
    PaymentTransaction(
        id: '4', title: 'Consultation payment', dateLabel: '21 Jun 2026', amount: 50, isIncome: true),
  ];
}

String formatMoney(double v) {
  final parts = v.abs().toStringAsFixed(2).split('.');
  final whole = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (m) => ',',
  );
  return '$whole.${parts[1]}';
}
