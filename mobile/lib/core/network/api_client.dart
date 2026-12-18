import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../constants/api_constants.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.fieldErrors = const {}});

  final String message;
  final int? statusCode;

  /// Per-field validation messages from the API, e.g. {'title': 'Title is required'}.
  final Map<String, String> fieldErrors;

  bool get isUnauthorized => statusCode == 401;

  /// The per-field messages when the API sent them, otherwise the general message.
  String get details =>
      fieldErrors.isEmpty ? message : fieldErrors.values.join('\n');

  @override
  String toString() => message;
}

/// Thin JSON client for the Paceify API. Returns the decoded response body; throws [ApiException].
class ApiClient {
  ApiClient({http.Client? httpClient, String baseUrl = ApiConstants.baseUrl})
      // Paths start with '/', so a trailing slash on the base would give '//auth/...'.
      : baseUrl = baseUrl.replaceFirst(RegExp(r'/+$'), ''),
        _http = httpClient ?? http.Client();

  final http.Client _http;
  final String baseUrl;

  String? token;

  /// Called when an authenticated request is rejected with 401 (expired or revoked token).
  void Function()? onUnauthorized;

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query);
  Future<Map<String, dynamic>> post(String path, [Object? body]) =>
      _send('POST', path, body: body);
  Future<Map<String, dynamic>> put(String path, [Object? body]) =>
      _send('PUT', path, body: body);
  Future<Map<String, dynamic>> patch(String path, [Object? body]) =>
      _send('PATCH', path, body: body);
  Future<Map<String, dynamic>> delete(String path) => _send('DELETE', path);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
  }) async {
    final uri = Uri.parse('$baseUrl$path').replace(
        queryParameters: (query == null || query.isEmpty) ? null : query);
    final request = http.Request(method, uri)
      ..headers['Content-Type'] = 'application/json'
      ..headers['Accept'] = 'application/json';
    final sentToken = token;
    if (sentToken != null) {
      request.headers['Authorization'] = 'Bearer $sentToken';
    }
    if (body != null) request.body = jsonEncode(body);

    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _http.send(request).timeout(ApiConstants.timeout),
      );
    } on TimeoutException {
      throw ApiException(
          'The server took too long to respond. Please try again.');
    } on http.ClientException {
      throw ApiException(
          'Cannot reach the Paceify server. Check your connection.');
    }

    Map<String, dynamic>? json;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) json = decoded;
    } on FormatException {
      json = null;
    }

    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        json != null) {
      return json;
    }

    // Only the session that sent the request is signed out: a late 401 for an old token
    // (another account, or before a password change) must not end the current one.
    if (response.statusCode == 401 && sentToken != null && sentToken == token) {
      onUnauthorized?.call();
    }
    final errors = json?['errors'];
    throw ApiException(
      json?['message'] as String? ?? 'Request failed (${response.statusCode})',
      statusCode: response.statusCode,
      fieldErrors:
          errors is Map ? errors.map((k, v) => MapEntry('$k', '$v')) : const {},
    );
  }
}
