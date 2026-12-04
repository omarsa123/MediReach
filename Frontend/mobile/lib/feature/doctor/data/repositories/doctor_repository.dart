import '../datasources/doctor_remote_data_source.dart';
import '../models/appointment_status.dart';
import '../models/doctor_appointment.dart';
import '../models/doctor_profile.dart';
import '../models/doctor_schedule.dart';
import '../models/edit_profile_draft.dart';

class DoctorRepository {
  DoctorRepository({DoctorRemoteDataSource? remote})
      : _remote = remote ?? DoctorRemoteDataSource();

  final DoctorRemoteDataSource _remote;

  Future<DoctorProfile> getProfile() async =>
      DoctorProfile.fromJson(await _remote.getProfile());

  /// بيحدّث الاسم (users/me) وبيانات الدكتور (providers/profile)، وبيتخطى الفاضي
  Future<void> updateProfile(EditProfileDraft draft) async {
    final user = draft.toUserJson();
    final provider = draft.toProviderJson();
    if (user.isNotEmpty) await _remote.updateUser(user);
    if (provider.isNotEmpty) await _remote.updateProviderProfile(provider);
  }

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

  Future<List<DoctorSchedule>> getSchedules() async {
    final rows = await _remote.getSchedules();
    return rows.map(DoctorSchedule.fromJson).toList();
  }

  Future<void> createSchedule(Map<String, dynamic> request) =>
      _remote.createSchedule(request);
}