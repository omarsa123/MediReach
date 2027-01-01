import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../auth/data/auth_repository.dart';

class PatientRemoteDataSource {
  PatientRemoteDataSource({
    ApiClient? apiClient,
    TokenStorage? tokenStorage,
  }) : _apiClient = apiClient ?? ApiClient(),
       _tokenStorage = tokenStorage ?? TokenStorage(),
       _authRepository = AuthRepository(tokenStorage: tokenStorage ?? TokenStorage());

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

  Map<String, dynamic> _data(dynamic response) {
    final root = _map(response);
    final value = root['data'];
    return value is Map ? Map<String, dynamic>.from(value) : root;
  }

  /// Loads the public service catalogue directly from the Services table.
  /// This endpoint is public, so it does not depend on provider records.
  Future<List<Map<String, dynamic>>> getAvailableServices() async {
    final response = await _apiClient.get(
      '/api/v1/services',
      queryParameters: const {'isAvailable': 'true'},
    );
    final data = _data(response);
    final rows = data['services'];
    if (rows is! List) return const [];
    return rows
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  Future<Map<String, dynamic>> getProfile() async {
    final response = await _authorized(
      (token) => _apiClient.get('/api/v1/patients/profile', token: token),
    );
    final data = _data(response);
    return _map(data['patient'] ?? data);
  }
  Future<Map<String, dynamic>> giveVideoRecordingConsent(
    String appointmentId,
  ) async {
    final response = await _authorized(
      (token) => _apiClient.post(
        '/api/v1/video/consent/${Uri.encodeComponent(appointmentId)}',
        token: token,
        body: const {'consent': true},
      ),
    );
    return _data(response);
  }

  Future<Map<String, dynamic>> getVideoRoomToken(
    String appointmentId,
  ) async {
    final response = await _authorized(
      (token) => _apiClient.get(
        '/api/v1/video/token/${Uri.encodeComponent(appointmentId)}',
        token: token,
      ),
    );
    return _data(response);
  }

  Future<Map<String, dynamic>> getVideoSessionStatus(
    String appointmentId,
  ) async {
    final response = await _authorized(
      (token) => _apiClient.get(
        '/api/v1/video/status/${Uri.encodeComponent(appointmentId)}',
        token: token,
      ),
    );
    return _data(response);
  }

  Future<Map<String, dynamic>> updatePatientProfile(
    Map<String, dynamic> payload,
  ) async {
    final response = await _authorized(
      (token) => _apiClient.patch(
        '/api/v1/patients/profile',
        token: token,
        body: payload,
      ),
    );
    final data = _data(response);
    return _map(data['patient'] ?? data);
  }

  Future<Map<String, dynamic>> updateUserProfile(
    Map<String, dynamic> payload,
  ) async {
    final response = await _authorized(
      (token) => _apiClient.patch(
        '/api/v1/users/me',
        token: token,
        body: payload,
      ),
    );
    final data = _data(response);
    return _map(data['user'] ?? data);
  }

  Future<List<Map<String, dynamic>>> searchProviders({
    String? search,
    String? providerType,
    String? specialization,
    String? deliveryMode,
    String? organizationId,
    double? maxPrice,
  }) async {
    final query = <String, String>{};
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    if (providerType != null && providerType.isNotEmpty) {
      query['providerType'] = providerType;
    }
    if (specialization != null && specialization.isNotEmpty) {
      query['specialization'] = specialization;
    }
    if (deliveryMode != null && deliveryMode.isNotEmpty) {
      query['deliveryMode'] = deliveryMode;
    }
    if (organizationId != null && organizationId.isNotEmpty) {
      query['organizationId'] = organizationId;
    }
    if (maxPrice != null) query['maxPrice'] = maxPrice.toString();

    // The API is paginated (20 records by default, maximum 100 per page).
    // Fetch every page so the Patient search screen receives the full result set.
    const pageSize = 100;
    final allRows = <Map<String, dynamic>>[];
    var page = 1;

    while (true) {
      final pageQuery = <String, String>{
        ...query,
        'page': page.toString(),
        'limit': pageSize.toString(),
      };
      final response = await _authorized(
        (token) => _apiClient.get(
          '/api/v1/patients/providers',
          token: token,
          queryParameters: pageQuery,
        ),
      );
      final data = _data(response);
      final rows = data['providers'];
      if (rows is! List || rows.isEmpty) break;

      allRows.addAll(
        rows.whereType<Map>().map((row) => Map<String, dynamic>.from(row)),
      );

      if (rows.length < pageSize) break;
      page++;
    }

    return allRows;
  }

  Future<Map<String, dynamic>> getProviderDetails(String providerId) async {
    final response = await _authorized(
      (token) => _apiClient.get(
        '/api/v1/patients/providers/${Uri.encodeComponent(providerId)}',
        token: token,
      ),
    );
    final data = _data(response);
    return _map(data['provider'] ?? data);
  }


  Future<List<Map<String, dynamic>>> getProviderAvailability({
    required String providerId,
    required int serviceId,
    required String date,
  }) async {
    final response = await _authorized(
      (token) => _apiClient.get(
        '/api/v1/patients/providers/${Uri.encodeComponent(providerId)}/availability',
        token: token,
        queryParameters: {
          'serviceId': serviceId.toString(),
          'date': date,
        },
      ),
    );
    final data = _data(response);
    final rows = data['slots'];
    if (rows is! List) return const [];
    return rows
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  Future<List<Map<String, dynamic>>> getAppointments({String? status}) async {
    final query = <String, String>{};
    if (status != null && status.isNotEmpty && status != 'All') {
      query['status'] = status;
    }
    final response = await _authorized(
      (token) => _apiClient.get(
        '/api/v1/patients/appointments',
        token: token,
        queryParameters: query,
      ),
    );
    final data = _data(response);
    final rows = data['appointments'];
    if (rows is! List) return const [];
    return rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> createAppointment({
    required int providerServiceId,
    required String appointmentDate,
    required String startTime,
    required String endTime,
    String? visitAddress,
    String? visitNotes,
  }) async {
    final response = await _authorized(
      (token) => _apiClient.post(
        '/api/v1/patients/appointments',
        token: token,
        body: {
        'providerServiceId': providerServiceId,
        'appointmentDate': appointmentDate,
        'startTime': startTime,
        'endTime': endTime,
        if (visitAddress != null && visitAddress.trim().isNotEmpty)
          'visitAddress': visitAddress.trim(),
        if (visitNotes != null && visitNotes.trim().isNotEmpty)
          'visitNotes': visitNotes.trim(),
        },
      ),
    );
    final data = _data(response);
    return _map(data['appointment'] ?? data);
  }

  Future<Map<String, dynamic>> cancelAppointment(String appointmentId) async {
    final response = await _authorized(
      (token) => _apiClient.patch(
        '/api/v1/patients/appointments/${Uri.encodeComponent(appointmentId)}/cancel',
        token: token,
      ),
    );
    final data = _data(response);
    return _map(data['appointment'] ?? data);
  }
  
}
