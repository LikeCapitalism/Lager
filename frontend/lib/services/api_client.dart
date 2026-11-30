import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../state/models.dart';

class ApiException implements Exception {
  const ApiException(this.status, this.message);

  final int status;
  final String message;

  @override
  String toString() => message;
}

typedef TokenPair = ({String accessToken, String refreshToken});

class ApiClient {
  ApiClient({
    required this.baseUrl,
    required this.session,
    required this.onTokens,
    required this.onExpired,
    http.Client? client,
  }) : _http = client ?? http.Client();

  final String baseUrl;
  final Session? Function() session;
  final void Function(TokenPair tokens) onTokens;
  final void Function() onExpired;
  final http.Client _http;
  Future<bool>? _refreshing;

  Uri _uri(String path, Map<String, String>? query) {
    final base = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return Uri.parse(
      '$base/api/v1$path',
    ).replace(queryParameters: query == null || query.isEmpty ? null : query);
  }

  Map<String, String> _headers({required bool json}) {
    final current = session();
    return {
      if (json) 'content-type': 'application/json',
      if (current != null) 'authorization': 'Bearer ${current.accessToken}',
      if (current?.activeWorkspaceId != null)
        'x-workspace-id': current!.activeWorkspaceId!,
    };
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    bool retry = true,
  }) async {
    final request = http.Request(method, _uri(path, query))
      ..headers.addAll(_headers(json: body != null));
    if (body != null) request.body = jsonEncode(body);
    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _http.send(request).timeout(const Duration(seconds: 20)),
      );
    } on TimeoutException {
      throw const ApiException(0, 'The server took too long to answer.');
    } on http.ClientException {
      throw const ApiException(
        0,
        "Can't reach the server. Check your connection.",
      );
    }
    if (response.statusCode == 401 && retry && session() != null) {
      if (await _refresh()) {
        return _send(method, path, body: body, query: query, retry: false);
      }
      onExpired();
      throw const ApiException(401, 'Your session expired. Sign in again.');
    }
    if (response.statusCode >= 400) {
      throw ApiException(response.statusCode, _errorOf(response));
    }
    return response;
  }

  String _errorOf(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> && decoded['error'] is String) {
        return decoded['error'] as String;
      }
    } on FormatException {
      return 'Unexpected response (${response.statusCode}).';
    }
    return 'Request failed (${response.statusCode}).';
  }

  Future<bool> _refresh() =>
      _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<bool> _doRefresh() async {
    final current = session();
    if (current == null) return false;
    try {
      final response = await _http.post(
        _uri('/auth/refresh', null),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'refreshToken': current.refreshToken}),
      );
      if (response.statusCode != 200) return false;
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      onTokens((
        accessToken: json['accessToken'] as String,
        refreshToken: json['refreshToken'] as String,
      ));
      return true;
    } on http.ClientException {
      return false;
    }
  }

  dynamic _decode(http.Response response) =>
      response.body.isEmpty ? null : jsonDecode(response.body);

  Future<dynamic> get(String path, {Map<String, String>? query}) async =>
      _decode(await _send('GET', path, query: query));

  Future<String> getText(String path) async => (await _send('GET', path)).body;

  Future<dynamic> post(String path, [Object? body]) async =>
      _decode(await _send('POST', path, body: body ?? const {}));

  Future<dynamic> patch(String path, Object body) async =>
      _decode(await _send('PATCH', path, body: body));

  Future<void> delete(String path) => _send('DELETE', path);
}
