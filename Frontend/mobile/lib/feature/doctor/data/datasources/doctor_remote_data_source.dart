import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../auth/data/auth_repository.dart';

/// بيكلم endpoints الـ provider بنفس طريقة PatientRemoteDataSource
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

  // GET /api/v1/providers/profile
  Future<Map<String, dynamic>> getProfile() async {
    final response = await _authorized(
      (token) => _apiClient.get('/api/v1/providers/profile', token: token),
    );
    final data = _data(response);
    return _map(data['provider'] ?? data);
  }

  // PATCH /api/v1/providers/profile
  Future<void> updateProviderProfile(Map<String, dynamic> body) async {
    await _authorized(
      (token) => _apiClient.patch('/api/v1/providers/profile', token: token, body: body),
    );
  }

  // PATCH /api/v1/users/me   (name / phone / address ...)
  Future<void> updateUser(Map<String, dynamic> body) async {
    await _authorized(
      (token) => _apiClient.patch('/api/v1/users/me', token: token, body: body),
    );
  }

  // GET /api/v1/providers/appointments?status=
  Future<List<Map<String, dynamic>>> getAppointments({String? status}) async {
    final response = await _authorized(
      (token) => _apiClient.get(
        '/api/v1/providers/appointments',
        token: token,
        queryParameters: status == null ? null : {'status': status},
      ),
    );
    final raw = _data(response)['appointments'];
    if (raw is! List) return const [];
    return raw.map(_map).toList();
  }

  // PATCH /api/v1/providers/appointments/:id/status   body: { "status": "Confirmed" }
  Future<Map<String, dynamic>> updateAppointmentStatus(
    String appointmentId,
    String status,
  ) async {
    final response = await _authorized(
      (token) => _apiClient.patch(
        '/api/v1/providers/appointments/$appointmentId/status',
        token: token,
        body: {'status': status},
      ),
    );
    final data = _data(response);
    return _map(data['appointment'] ?? data);
  }

  // GET /api/v1/providers/schedules
  Future<List<Map<String, dynamic>>> getSchedules() async {
    final response = await _authorized(
      (token) => _apiClient.get('/api/v1/providers/schedules', token: token),
    );
    final raw = _data(response)['schedules'];
    if (raw is! List) return const [];
    return raw.map(_map).toList();
  }

  // POST /api/v1/providers/schedules
  Future<void> createSchedule(Map<String, dynamic> body) async {
    await _authorized(
      (token) => _apiClient.post('/api/v1/providers/schedules', token: token, body: body),
    );
  }
}