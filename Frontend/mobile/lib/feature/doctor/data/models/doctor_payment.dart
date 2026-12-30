import 'api_dates.dart';

/// صف من GET /api/v1/payments/provider
class DoctorPayment {
  const DoctorPayment({
    required this.id,
    required this.amount,
    required this.status,
    required this.method,
    required this.patientName,
    this.appointmentDate,
  });

  factory DoctorPayment.fromJson(Map<String, dynamic> j) => DoctorPayment(
        id: (j['paymentId'] ?? '').toString(),
        amount: toDouble(j['amount']),
        status: (j['paymentStatus'] ?? j['status'] ?? 'Pending').toString(),
        method: (j['paymentMethod'] ?? '').toString(),
        patientName: (j['patientName'] ?? 'Patient').toString(),
        appointmentDate: parseApiDate(j['appointmentDate']),
      );

  final String id;
  final double amount;
  final String status; // Pending / Paid / Failed / Refunded
  final String method; // Online / AtOrganizer
  final String patientName;
  final DateTime? appointmentDate;

  bool get isPaid => status.toLowerCase() == 'paid';
  bool get isPending => status.toLowerCase() == 'pending';
  bool get isRefunded => status.toLowerCase() == 'refunded';

  bool get isToday {
    final d = appointmentDate;
    if (d == null) return false;
    final n = DateTime.now();
    return d.year == n.year && d.month == n.month && d.day == n.day;
  }

  String get dateLabel => appointmentDate == null ? '' : formatDay(appointmentDate!);
}