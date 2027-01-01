import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../auth/data/auth_repository.dart';

/// بيكلم endpoints الدكتور في الباك اند بنفس طريقة PatientRemoteDataSource
class DoctorRemoteDataSource {
  DoctorRemoteDataSource({
    ApiClient? apiClient,
    TokenStorage? tokenStorage,
  })  : _apiClient = apiClient ?? ApiClient(),
        _tokenStorage = tokenStorage ?? TokenStorage(),
        _authRepository =
            AuthRepository(tokenStorage: tokenStorage ?? TokenStorage());

  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;
  final AuthRepository _authRepository;

  Future<String> _accessToken() async {
    final token = await _tokenStorage.getAccessToken();
    if (token == null || token.trim().isEmpty) {
      throw const UnauthorizedException(
        message: 'Your session has expired. Please sign in again.',
      );
    }
    return token;
  }

  /// بيجرب الطلب، ولو الـ token انتهى بيجدده مرة ويعيد الطلب
  Future<T> _authorized<T>(Future<T> Function(String token) request) async {
    final token = await _accessToken();
    try {
      return await request(token);
    } on UnauthorizedException {
      final refreshed = await _authRepository.refreshToken();
      if (refreshed == null || refreshed.accessToken.trim().isEmpty) {
        rethrow;
      }
      return request(refreshed.accessToken);
    }
  }

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    throw const FormatException('Invalid response format received from server.');
  }

  /// الباك اند بيرد { success, message, data: {...} }
  Map<String, dynamic> _data(dynamic response) {
    final root = _map(response);
    final value = root['data'];
    return value is Map ? Map<String, dynamic>.from(value) : root;
  }

  /// بيجيب قايمة بالمفتاح، ولو المفتاح مش موجود بياخد أول قايمة في الرد
  List<Map<String, dynamic>> _list(Map<String, dynamic> data, String key) {
    dynamic raw = data[key];
    if (raw is! List) {
      for (final v in data.values) {
        if (v is List) {
          raw = v;
          break;
        }
      }
    }
    if (raw is! List) return const [];
    return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  // ───────────── البروفايل ─────────────

  Future<Map<String, dynamic>> getProfile() async {
    final r = await _authorized((t) => _apiClient.get('/api/v1/providers/profile', token: t));
    final d = _data(r);
    return _map(d['provider'] ?? d);
  }

  Future<void> updateProviderProfile(Map<String, dynamic> body) async {
    await _authorized((t) => _apiClient.patch('/api/v1/providers/profile', token: t, body: body));
  }

  Future<void> updateUser(Map<String, dynamic> body) async {
    await _authorized((t) => _apiClient.patch('/api/v1/users/me', token: t, body: body));
  }

  // ───────────── الداشبورد والمرضى ─────────────

  Future<Map<String, dynamic>> getDashboard() async {
    final r = await _authorized((t) => _apiClient.get('/api/v1/providers/dashboard', token: t));
    final d = _data(r);
    return _map(d['dashboard'] ?? d);
  }

  Future<List<Map<String, dynamic>>> getPatients() async {
    final r = await _authorized((t) => _apiClient.get('/api/v1/providers/patients', token: t));
    return _list(_data(r), 'patients');
  }

  Future<Map<String, dynamic>> getPatient(String patientId) async {
    final r = await _authorized((t) => _apiClient.get('/api/v1/providers/patients/$patientId', token: t));
    final d = _data(r);
    return _map(d['patient'] ?? d);
  }

  // ───────────── المواعيد ─────────────

  Future<List<Map<String, dynamic>>> getAppointments({String? status}) async {
    final r = await _authorized((t) => _apiClient.get(
          '/api/v1/providers/appointments',
          token: t,
          queryParameters: status == null ? null : {'status': status},
        ));
    return _list(_data(r), 'appointments');
  }

  Future<Map<String, dynamic>> getAppointment(String appointmentId) async {
    final r = await _authorized(
        (t) => _apiClient.get('/api/v1/providers/appointments/$appointmentId', token: t));
    final d = _data(r);
    return _map(d['appointment'] ?? d);
  }

  Future<Map<String, dynamic>> updateAppointmentStatus(String appointmentId, String status) async {
    final r = await _authorized((t) => _apiClient.patch(
          '/api/v1/providers/appointments/$appointmentId/status',
          token: t,
          body: {'status': status},
        ));
    final d = _data(r);
    return _map(d['appointment'] ?? d);
  }

  // ───────────── الجداول والجهات ─────────────

  Future<List<Map<String, dynamic>>> getAssignments() async {
    final r = await _authorized((t) => _apiClient.get('/api/v1/providers/assignments', token: t));
    return _list(_data(r), 'assignments');
  }

  Future<List<Map<String, dynamic>>> getSchedules() async {
    final r = await _authorized((t) => _apiClient.get('/api/v1/providers/schedules', token: t));
    return _list(_data(r), 'schedules');
  }

  Future<void> createSchedule(Map<String, dynamic> body) async {
    await _authorized((t) => _apiClient.post('/api/v1/providers/schedules', token: t, body: body));
  }

  Future<void> updateSchedule(String scheduleId, Map<String, dynamic> body) async {
    await _authorized((t) => _apiClient.patch('/api/v1/providers/schedules/$scheduleId', token: t, body: body));
  }

  /// محتاج method اسمها delete في ApiClient (الـ snippet في README)
  Future<void> deleteSchedule(String scheduleId) async {
    await _authorized((t) => _apiClient.delete('/api/v1/providers/schedules/$scheduleId', token: t));
  }

  // ───────────── الروشتة والتقرير ─────────────

  Future<void> createPrescription(Map<String, dynamic> body) async {
    await _authorized((t) => _apiClient.post('/api/v1/providers/prescriptions', token: t, body: body));
  }

  Future<void> createMedicalNote(Map<String, dynamic> body) async {
    await _authorized((t) => _apiClient.post('/api/v1/providers/medical-notes', token: t, body: body));
  }

  // ───────────── الإشعارات والمدفوعات ─────────────

  Future<List<Map<String, dynamic>>> getNotifications() async {
    final r = await _authorized((t) => _apiClient.get('/api/v1/notifications', token: t));
    return _list(_data(r), 'notifications');
  }

  Future<void> markNotificationRead(String id) async {
    await _authorized((t) => _apiClient.patch('/api/v1/notifications/$id/read', token: t));
  }

  Future<void> markAllNotificationsRead() async {
    await _authorized((t) => _apiClient.patch('/api/v1/notifications/read-all', token: t));
  }

  Future<List<Map<String, dynamic>>> getProviderPayments() async {
    final r = await _authorized((t) => _apiClient.get('/api/v1/payments/provider', token: t));
    return _list(_data(r), 'payments');
  }
}