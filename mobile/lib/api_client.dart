import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({String? token, String? baseUrl})
      : token = token,
        baseUrl = baseUrl ?? const String.fromEnvironment(
          'API_BASE_URL',
          defaultValue: 'https://safad123.pythonanywhere.com/api',
        );

  final String? token;
  final String baseUrl;
  final http.Client _client = http.Client();

  Uri _uri(String path, [Map<String, String>? query]) {
    final normalizedPath = path.startsWith('/') ? path.substring(1) : path;
    return Uri.parse('$baseUrl/$normalizedPath').replace(queryParameters: query);
  }

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Token $token',
      };

  Future<dynamic> get(String path, {Map<String, String>? query}) async {
    final response = await _client.get(_uri(path, query), headers: _headers);
    return _decode(response);
  }

  Future<dynamic> post(String path, {Map<String, dynamic>? body}) async {
    final response = await _client.post(
      _uri(path),
      headers: {..._headers, 'Content-Type': 'application/json'},
      body: jsonEncode(body ?? {}),
    );
    return _decode(response);
  }

  Future<dynamic> sendMultipart(String method, String path, {Map<String, String>? fields, Map<String, String>? filePaths}) async {
    final request = http.MultipartRequest(method, _uri(path))
      ..headers.addAll(_headers)
      ..fields.addAll(fields ?? {});
    for (final entry in (filePaths ?? {}).entries) {
      request.files.add(await http.MultipartFile.fromPath(entry.key, entry.value));
    }
    final streamedResponse = await _client.send(request);
    final response = await http.Response.fromStream(streamedResponse);
    return _decode(response);
  }

  dynamic _decode(http.Response response) {
    dynamic data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      data = null;
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String detail = 'Request failed (${response.statusCode})';
      if (data is Map<String, dynamic>) {
        final raw = data['detail'] ??
            data['non_field_errors'] ??
            (data.values.isNotEmpty ? data.values.first : null);
        if (raw is List && raw.isNotEmpty) {
          detail = raw.first.toString();
        } else if (raw != null) {
          detail = raw.toString();
        }
      }
      throw ApiException(detail, statusCode: response.statusCode);
    }
    return data;
  }
}
