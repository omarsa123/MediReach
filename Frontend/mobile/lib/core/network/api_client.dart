import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'api_exceptions.dart';

class ApiClient {
  static const String _configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );

  static String get defaultBaseUrl {
    if (_configuredBaseUrl.trim().isNotEmpty) {
      return _configuredBaseUrl.trim();
    }
    return '  https://spindle-trousers-scarce.ngrok-free.dev';
  }

  final String baseUrl;
  final http.Client _client;

  static const Duration timeoutDuration = Duration(seconds: 15);

  ApiClient({String? baseUrl, http.Client? client})
    : baseUrl = _normalizeBaseUrl(baseUrl ?? defaultBaseUrl),
      _client = client ?? http.Client();

  // ============================================================
  // Helpers
  // ============================================================

  static String _normalizeBaseUrl(String url) {
    final normalized = url.trim().replaceAll(RegExp(r'/+$'), '');

    if (normalized.isEmpty) {
      throw ArgumentError('Base URL cannot be empty');
    }

    final uri = Uri.parse(normalized);

    if (!uri.hasScheme || !uri.hasAuthority) {
      throw ArgumentError('Invalid Base URL: $url');
    }

    return normalized;
  }

  Map<String, String> _headers([String? token]) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      // Avoid the HTML interstitial page sometimes returned by ngrok free URLs.
      'ngrok-skip-browser-warning': 'true',
    };

    if (token != null && token.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${token.trim()}';
    }

    return headers;
  }

  Uri _buildUri(String path, [Map<String, String>? queryParameters]) {
    final cleanPath = path.startsWith('/') ? path : '/$path';

    final uri = Uri.parse('$baseUrl$cleanPath');

    if (queryParameters != null && queryParameters.isNotEmpty) {
      return uri.replace(queryParameters: queryParameters);
    }

    return uri;
  }

  // ============================================================
  // GET
  // ============================================================

  Future<dynamic> get(
    String path, {
    String? token,
    Map<String, String>? queryParameters,
  }) async {
    try {
      final uri = _buildUri(path, queryParameters);

      final response = await _client
          .get(uri, headers: _headers(token))
          .timeout(timeoutDuration);

      return _handleResponse(response);
    } on TimeoutException {
      throw const NetworkException(
        message: 'Request timed out. Please try again.',
      );
    } on SocketException catch (error) {
      throw NetworkException(
        message: 'Cannot reach the API server ($baseUrl). ${error.message}',
      );
    } on HttpException {
      throw const NetworkException(
        message: 'Unable to reach the server. Please try again later.',
      );
    } on http.ClientException catch (error) {
      throw NetworkException(
        message: 'Unable to connect to $baseUrl. ${error.message}',
      );
    }
  }

  // ============================================================
  // POST
  // ============================================================

  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) async {
    try {
      final uri = _buildUri(path);

      final response = await _client
          .post(
            uri,
            headers: _headers(token),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(timeoutDuration);

      return _handleResponse(response);
    } on TimeoutException {
      throw const NetworkException(
        message: 'Request timed out. Please try again.',
      );
    } on SocketException catch (error) {
      throw NetworkException(
        message: 'Cannot reach the API server ($baseUrl). ${error.message}',
      );
    } on HttpException {
      throw const NetworkException(
        message: 'Unable to reach the server. Please try again later.',
      );
    } on http.ClientException catch (error) {
      throw NetworkException(
        message: 'Unable to connect to $baseUrl. ${error.message}',
      );
    }
  }

  // ============================================================
  // PATCH
  // ============================================================

  Future<dynamic> patch(
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) async {
    try {
      final uri = _buildUri(path);

      final response = await _client
          .patch(
            uri,
            headers: _headers(token),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(timeoutDuration);

      return _handleResponse(response);
    } on TimeoutException {
      throw const NetworkException(
        message: 'Request timed out. Please try again.',
      );
    } on SocketException catch (error) {
      throw NetworkException(
        message: 'Cannot reach the API server ($baseUrl). ${error.message}',
      );
    } on HttpException {
      throw const NetworkException(
        message: 'Unable to reach the server. Please try again later.',
      );
    } on http.ClientException catch (error) {
      throw NetworkException(
        message: 'Unable to connect to $baseUrl. ${error.message}',
      );
    }
  }

  // ============================================================
  // DELETE
  // ============================================================

  Future<dynamic> delete(String path, {String? token}) async {
    try {
      final uri = _buildUri(path);
      final response = await _client
          .delete(
            uri,
            headers: _headers(token),
          ) // نفس الـ headers اللي بتستخدميها في patch
          .timeout(timeoutDuration); // نفس الـ timeout
      return _handleResponse(response); // نفس معالجة الرد
    } on TimeoutException {
      throw const NetworkException(
        message: 'Request timed out. Please try again.',
      );
    } on SocketException catch (error) {
      throw NetworkException(
        message: 'Cannot reach the API server ($baseUrl). ${error.message}',
      );
    } on HttpException {
      throw const NetworkException(
        message: 'Unable to reach the server. Please try again later.',
      );
    } on http.ClientException catch (error) {
      throw NetworkException(
        message: 'Unable to connect to $baseUrl. ${error.message}',
      );
    }
  }

  // ============================================================
  // Response Handling
  // ============================================================

  String _fallbackErrorMessage(int statusCode) {
    if (statusCode == 400 || statusCode == 422) {
      return 'Some of the information is invalid. Please review it and try again.';
    }
    if (statusCode == 401) {
      return 'Your session has expired. Please sign in again.';
    }
    if (statusCode == 403) {
      return 'You do not have permission to perform this action.';
    }
    if (statusCode == 404) {
      return 'The requested information could not be found.';
    }
    if (statusCode == 409) {
      return 'This request conflicts with existing information.';
    }
    if (statusCode == 413) {
      return 'The selected file is too large. Choose a smaller file.';
    }
    if (statusCode == 429) {
      return 'Too many requests. Please wait a moment and try again.';
    }
    if (statusCode >= 500) {
      return 'The server is temporarily unavailable. Please try again later.';
    }
    return 'We could not complete your request. Please try again.';
  }

  String? _validationMessage(dynamic errors) {
    if (errors is List && errors.isNotEmpty) {
      final first = errors.first;
      if (first is Map) {
        return (first['message'] ?? first['msg'] ?? first['error'])?.toString();
      }
      return first.toString();
    }
    if (errors is Map && errors.isNotEmpty) {
      final firstValue = errors.values.first;
      if (firstValue is List && firstValue.isNotEmpty) {
        return firstValue.first.toString();
      }
      return firstValue.toString();
    }
    return null;
  }

  dynamic _handleResponse(http.Response response) {
    dynamic jsonBody;

    try {
      if (response.body.isNotEmpty) {
        jsonBody = jsonDecode(response.body);
      }
    } on FormatException {
      throw ApiException(
        message:
            'Invalid response format from server '
            '(${response.statusCode})',
        statusCode: response.statusCode,
      );
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return jsonBody;
    }

    String message = _fallbackErrorMessage(response.statusCode);
    String? code;
    Map<String, dynamic>? data;

    if (jsonBody is Map) {
      final root = Map<String, dynamic>.from(jsonBody);
      final rawMessage = root['message'] ?? root['error'] ?? root['detail'];
      if (rawMessage != null && rawMessage.toString().trim().isNotEmpty) {
        message = rawMessage.toString().trim();
      }

      code = root['code']?.toString();

      if (root['data'] is Map) {
        data = Map<String, dynamic>.from(root['data'] as Map);
      }

      // Express/Node validation middleware often returns errors as a list or map.
      final validation = root['errors'] ?? data?['errors'];
      final validationMessage = _validationMessage(validation);
      if (validationMessage != null &&
          (rawMessage == null || rawMessage.toString().trim().isEmpty)) {
        message = validationMessage;
      }
    }

    if (code == 'EMAIL_NOT_VERIFIED') {
      final email = data?['email']?.toString() ?? '';

      throw EmailNotVerifiedException(email: email, message: message);
    }

    if (response.statusCode == 401) {
      throw UnauthorizedException(message: message);
    }

    throw ApiException(
      message: message,
      statusCode: response.statusCode,
      code: code,
      data: data,
    );
  }
}
