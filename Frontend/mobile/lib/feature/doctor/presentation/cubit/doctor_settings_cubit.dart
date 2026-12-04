import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/availability_draft.dart';
import '../../data/models/edit_profile_draft.dart';
import '../../data/repositories/doctor_repository.dart';
import './doctor_settings_state.dart';

/// جدول المواعيد وتعديل البروفايل. بيتعمل لكل شاشة (BlocProvider في DoctorRoutes)
/// عشان منلمسش DoctorCubit بتاعك.
class DoctorSettingsCubit extends Cubit<DoctorSettingsState> {
  DoctorSettingsCubit({DoctorRepository? repository})
      : _repository = repository ?? DoctorRepository(),
        super(const DoctorSettingsState());

  final DoctorRepository _repository;

  Future<void> loadSchedules() async {
    emit(state.copyWith(status: SettingsStatus.loading, message: null));
    try {
      final schedules = await _repository.getSchedules();
      if (isClosed) return;
      emit(state.copyWith(status: SettingsStatus.success, schedules: schedules, message: null));
    } catch (error) {
      if (isClosed) return;
      emit(state.copyWith(status: SettingsStatus.failure, message: error.toString()));
    }
  }

  /// بيرجّع null لو نجح، أو رسالة الخطأ لو فشل
  Future<String?> saveAvailability(AvailabilityDraft draft) async {
    final requests = draft
        .toScheduleRequests()
        .where((r) => !state.schedules.any((s) => s.matches(r)))
        .toList();

    if (requests.isEmpty) {
      return 'These days are already in your schedule';
    }

    emit(state.copyWith(saving: true, message: state.message));
    try {
      for (final r in requests) {
        await _repository.createSchedule(r);
      }
      final schedules = await _repository.getSchedules();
      if (!isClosed) {
        emit(state.copyWith(saving: false, schedules: schedules, message: null));
      }
      return null;
    } catch (error) {
      if (!isClosed) emit(state.copyWith(saving: false, message: state.message));
      return error.toString();
    }
  }

  Future<String?> updateProfile(EditProfileDraft draft) async {
    emit(state.copyWith(saving: true, message: state.message));
    try {
      await _repository.updateProfile(draft);
      if (!isClosed) emit(state.copyWith(saving: false, message: null));
      return null;
    } catch (error) {
      if (!isClosed) emit(state.copyWith(saving: false, message: state.message));
      return error.toString();
    }
  }
}