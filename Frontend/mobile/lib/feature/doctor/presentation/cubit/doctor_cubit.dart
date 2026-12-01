import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/appointment_status.dart';
import '../../data/repositories/doctor_repository.dart';
import 'doctor_state.dart';

/// بيدير داتا الدكتور (بروفايل + مواعيد) بين الـ UI والـ API.
/// الشاشات بتنادي الـ Cubit ومش بتعمل repository بنفسها.
class DoctorCubit extends Cubit<DoctorState> {
  DoctorCubit({DoctorRepository? repository})
      : _repository = repository ?? DoctorRepository(),
        super(const DoctorState());

  final DoctorRepository _repository;

  /// الداشبورد: بروفايل الدكتور + كل المواعيد
  Future<void> loadDashboard() => _load(withProfile: true);

  /// المواعيد بس (pull to refresh في شاشة المواعيد)
  Future<void> loadAppointments() => _load(withProfile: false);

  Future<void> _load({required bool withProfile}) async {
    emit(state.copyWith(status: DoctorStatus.loading, message: null));
    try {
      final appointments = await _repository.getAppointments();
      final profile = withProfile ? await _repository.getProfile() : null;
      if (isClosed) return;
      emit(state.copyWith(
        status: DoctorStatus.success,
        message: null,
        appointments: appointments,
        profile: profile,
      ));
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(
        status: DoctorStatus.failure,
        message: error.toString(),
      ));
    }
  }

  /// بيغير حالة موعد (Accept / Decline / Start / Complete).
  /// بيرجّع null لو نجح، أو رسالة الخطأ لو فشل (الشاشة تعرضها في SnackBar).
  Future<String?> updateAppointmentStatus(
    String appointmentId,
    AppointmentStatus next,
  ) async {
    emit(state.copyWith(updatingId: appointmentId, message: state.message));
    try {
      final saved =
          await _repository.updateAppointmentStatus(appointmentId, next);
      if (isClosed) return null;
      final updated = state.appointments
          .map((a) => a.id == appointmentId ? a.copyWith(status: saved) : a)
          .toList();
      emit(state.copyWith(
        appointments: updated,
        message: state.message,
        clearUpdatingId: true,
      ));
      return null;
    } catch (error) {
      if (!isClosed) {
        emit(state.copyWith(message: state.message, clearUpdatingId: true));
      }
      return error.toString();
    }
  }
}
