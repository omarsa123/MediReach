import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/models/patient_ui_models.dart';
import '../data/repositories/patient_repository.dart';
import 'patient_state.dart';

/// Coordinates Patient feature requests between the UI and data layer.
/// Views should call this Cubit instead of creating repositories directly.
class PatientCubit extends Cubit<PatientState> {
  PatientCubit({PatientRepository? repository})
      : _repository = repository ?? PatientRepository(),
        super(const PatientState());

  final PatientRepository _repository;

  Future<T> _execute<T>(Future<T> Function() request) async {
    emit(state.copyWith(status: PatientStatus.loading, message: null));
    try {
      final result = await request();
      if (!isClosed) {
        emit(state.copyWith(status: PatientStatus.success, message: null));
      }
      return result;
    } catch (error) {
      if (!isClosed) {
        emit(state.copyWith(
          status: PatientStatus.failure,
          message: error.toString(),
        ));
      }
      rethrow;
    }
  }

  Future<List<HomeService>> getAvailableServices() =>
      _execute(_repository.getAvailableServices);

  Future<Map<String, dynamic>> getPatientProfile() =>
      _execute(_repository.getPatientProfile);

  Future<Map<String, dynamic>> updatePatientProfile(
    Map<String, dynamic> patientFields,
  ) =>
      _execute(() => _repository.updatePatientProfile(patientFields));

  Future<Map<String, dynamic>> updateUserProfile(
    Map<String, dynamic> userFields,
  ) =>
      _execute(() => _repository.updateUserProfile(userFields));

  Future<List<HealthcareProvider>> searchProviders({
    String? search,
    String? providerType,
    String? deliveryMode,
    double? maxPrice,
  }) =>
      _execute(() => _repository.searchProviders(
            search: search,
            providerType: providerType,
            deliveryMode: deliveryMode,
            maxPrice: maxPrice,
          ));

  Future<HealthcareProvider> getProviderDetails(String providerId) =>
      _execute(() => _repository.getProviderDetails(providerId));

  Future<List<String>> getProviderAvailability({
    required HealthcareProvider provider,
    required HomeService service,
    required DateTime date,
  }) =>
      _execute(() => _repository.getProviderAvailability(
            provider: provider,
            service: service,
            date: date,
          ));

  Future<List<PatientAppointment>> getAppointments({String? status}) =>
      _execute(() => _repository.getAppointments(status: status));

  Future<PatientAppointment> createAppointment({
    required HealthcareProvider provider,
    required HomeService service,
    required DateTime date,
    required String startTime,
    required int durationMinutes,
    String? address,
    String? notes,
  }) =>
      _execute(() => _repository.createAppointment(
            provider: provider,
            service: service,
            date: date,
            startTime: startTime,
            durationMinutes: durationMinutes,
            address: address,
            notes: notes,
          ));

  Future<void> cancelAppointment(String appointmentId) =>
      _execute(() => _repository.cancelAppointment(appointmentId));


  Future<Map<String, dynamic>> giveVideoRecordingConsent(
    String appointmentId,
  ) =>
      _execute(() => _repository.giveVideoRecordingConsent(appointmentId));

  Future<Map<String, dynamic>> getVideoRoomToken(String appointmentId) =>
      _execute(() => _repository.getVideoRoomToken(appointmentId));

  Future<Map<String, dynamic>> getVideoSessionStatus(String appointmentId) =>
      _execute(() => _repository.getVideoSessionStatus(appointmentId));
}
