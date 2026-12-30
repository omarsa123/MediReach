import 'api_dates.dart';

/// GET /api/v1/providers/dashboard
class DashboardStats {
  const DashboardStats({
    this.todayCount = 0,
    this.patientCount = 0,
    this.averageRating = 0,
    this.reviewCount = 0,
    this.pendingCount = 0,
    this.confirmedCount = 0,
    this.completedCount = 0,
  });

  factory DashboardStats.fromJson(Map<String, dynamic> j) => DashboardStats(
        todayCount: toInt(j['todayCount']),
        patientCount: toInt(j['patientCount']),
        averageRating: toDouble(j['averageRating']),
        reviewCount: toInt(j['reviewCount']),
        pendingCount: toInt(j['pendingCount']),
        confirmedCount: toInt(j['confirmedCount']),
        completedCount: toInt(j['completedCount']),
      );

  final int todayCount;
  final int patientCount; // كل المرضى
  final double averageRating;
  final int reviewCount;
  final int pendingCount;
  final int confirmedCount;
  final int completedCount;

  String get ratingLabel => reviewCount == 0 ? '—' : averageRating.toStringAsFixed(1);
}