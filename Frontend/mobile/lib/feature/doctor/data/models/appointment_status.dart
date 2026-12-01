/// الحالات اللي الباك اند بيستخدمها (Provider.updateAppointmentStatus)
enum AppointmentStatus { pending, confirmed, inProgress, completed, cancelled }

extension AppointmentStatusX on AppointmentStatus {
  String get label => switch (this) {
        AppointmentStatus.pending => 'Pending',
        AppointmentStatus.confirmed => 'Confirmed',
        AppointmentStatus.inProgress => 'In progress',
        AppointmentStatus.completed => 'Completed',
        AppointmentStatus.cancelled => 'Cancelled',
      };

  /// القيمة اللي بتتبعت للـ API وبترجع منه
  String get apiValue => switch (this) {
        AppointmentStatus.pending => 'Pending',
        AppointmentStatus.confirmed => 'Confirmed',
        AppointmentStatus.inProgress => 'InProgress',
        AppointmentStatus.completed => 'Completed',
        AppointmentStatus.cancelled => 'Cancelled',
      };

  /// لسه ممكن يحصل فيه حاجة (مش خلص ولا اتلغى)
  bool get isActive =>
      this == AppointmentStatus.pending ||
      this == AppointmentStatus.confirmed ||
      this == AppointmentStatus.inProgress;
}

AppointmentStatus appointmentStatusFromApi(Object? raw) {
  switch ((raw ?? '').toString().replaceAll('_', '').toLowerCase()) {
    case 'confirmed':
      return AppointmentStatus.confirmed;
    case 'inprogress':
      return AppointmentStatus.inProgress;
    case 'completed':
      return AppointmentStatus.completed;
    case 'cancelled':
    case 'canceled':
      return AppointmentStatus.cancelled;
    default:
      return AppointmentStatus.pending;
  }
}
