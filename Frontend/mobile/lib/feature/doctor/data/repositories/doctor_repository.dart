import '../datasources/doctor_remote_data_source.dart';
import '../models/appointment_status.dart';
import '../models/doctor_appointment.dart';
import '../models/doctor_profile.dart';

class DoctorRepository {
  DoctorRepository({DoctorRemoteDataSource? remote})
      : _remote = remote ?? DoctorRemoteDataSource();

  final DoctorRemoteDataSource _remote;

  Future<DoctorProfile> getProfile() async =>
      DoctorProfile.fromJson(await _remote.getProfile());

  Future<List<DoctorAppointment>> getAppointments({
    AppointmentStatus? status,
  }) async {
    final rows = await _remote.getAppointments(status: status?.apiValue);
    return rows.map(DoctorAppointment.fromJson).toList();
  }

  /// بيرجّع الحالة اللي السيرفر ثبّتها
  Future<AppointmentStatus> updateAppointmentStatus(
    String appointmentId,
    AppointmentStatus next,
  ) async {
    final row =
        await _remote.updateAppointmentStatus(appointmentId, next.apiValue);
    return appointmentStatusFromApi(row['status'] ?? next.apiValue);
  }
}
