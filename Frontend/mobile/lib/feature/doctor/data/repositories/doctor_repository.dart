import '../datasources/doctor_remote_data_source.dart';
import '../models/appointment_extras.dart';
import '../models/appointment_status.dart';
import '../models/dashboard_stats.dart';
import '../models/doctor_appointment.dart';
import '../models/doctor_notification.dart';
import '../models/doctor_payment.dart';
import '../models/doctor_profile.dart';
import '../models/doctor_schedule.dart';
import '../models/edit_profile_draft.dart';
import '../models/medical_report_draft.dart';
import '../models/patient_details_model.dart';
import '../models/patient_summary.dart';
import '../models/prescription_draft.dart';

class DoctorRepository {
  DoctorRepository({DoctorRemoteDataSource? remote})
      : _remote = remote ?? DoctorRemoteDataSource();

  final DoctorRemoteDataSource _remote;

  // البروفايل
  Future<DoctorProfile> getProfile() async =>
      DoctorProfile.fromJson(await _remote.getProfile());

  Future<void> updateProfile(EditProfileDraft draft) async {
    final user = draft.toUserJson();
    final provider = draft.toProviderJson();
    if (user.isNotEmpty) await _remote.updateUser(user);
    if (provider.isNotEmpty) await _remote.updateProviderProfile(provider);
  }

  // الداشبورد والمرضى
  Future<DashboardStats> getDashboardStats() async =>
      DashboardStats.fromJson(await _remote.getDashboard());

  Future<List<PatientSummary>> getPatients() async =>
      (await _remote.getPatients()).map(PatientSummary.fromJson).toList();

  Future<PatientDetailsModel> getPatient(String patientId) async =>
      PatientDetailsModel.fromJson(await _remote.getPatient(patientId));

  // المواعيد
  Future<List<DoctorAppointment>> getAppointments({AppointmentStatus? status}) async {
    final rows = await _remote.getAppointments(status: status?.apiValue);
    return rows.map(DoctorAppointment.fromJson).toList();
  }

  Future<AppointmentExtras> getAppointmentExtras(String appointmentId) async =>
      AppointmentExtras.fromJson(await _remote.getAppointment(appointmentId));

  /// بيرجّع الحالة اللي السيرفر ثبّتها
  Future<AppointmentStatus> updateAppointmentStatus(String appointmentId, AppointmentStatus next) async {
    final row = await _remote.updateAppointmentStatus(appointmentId, next.apiValue);
    return appointmentStatusFromApi(row['status'] ?? next.apiValue);
  }

  // الجداول
  Future<List<ProviderAssignment>> getAssignments() async =>
      (await _remote.getAssignments())
          .map(ProviderAssignment.fromJson)
          .where((a) => a.isApproved)
          .toList();

  Future<List<DoctorSchedule>> getSchedules() async =>
      (await _remote.getSchedules()).map(DoctorSchedule.fromJson).toList();

  Future<void> createSchedule(Map<String, dynamic> request) => _remote.createSchedule(request);

  Future<void> setScheduleActive(String scheduleId, bool active) =>
      _remote.updateSchedule(scheduleId, {'isActive': active});

  Future<void> deleteSchedule(String scheduleId) => _remote.deleteSchedule(scheduleId);

  // الروشتة والتقرير
  Future<void> createPrescription(String appointmentId, PrescriptionDraft draft) =>
      _remote.createPrescription({
        'appointmentId': appointmentId,
        'medications': [
          for (final m in draft.medications)
            {
              'name': m.name,
              'dosage': m.dosage,
              'frequency': m.frequency,
              'duration': m.duration,
            },
        ],
        if (draft.instructions.trim().isNotEmpty) 'notes': draft.instructions.trim(),
      });

  Future<void> createMedicalNote({
    required String appointmentId,
    required String patientId,
    required MedicalReportDraft draft,
  }) =>
      _remote.createMedicalNote({
        'appointmentId': appointmentId,
        'patientId': patientId,
        'content': draft.toContent(),
      });

  // الإشعارات والمدفوعات
  Future<List<DoctorNotification>> getNotifications() async =>
      (await _remote.getNotifications()).map(DoctorNotification.fromJson).toList();

  Future<void> markNotificationRead(String id) => _remote.markNotificationRead(id);

  Future<void> markAllNotificationsRead() => _remote.markAllNotificationsRead();

  Future<List<DoctorPayment>> getPayments() async =>
      (await _remote.getProviderPayments()).map(DoctorPayment.fromJson).toList();
}