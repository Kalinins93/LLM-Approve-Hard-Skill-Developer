import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';

class ApiClient {
  String? token;

  Map<String, String> headers({bool jsonBody = false}) => {
        if (jsonBody) 'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Uri _uri(String path) => Uri.parse('${AppConfig.apiBaseUrl}$path');

  Future<Map<String, dynamic>> getJson(String path) async {
    final resp = await http.get(_uri(path), headers: headers());
    return _decode(resp);
  }

  Future<Map<String, dynamic>> postJson(String path, Map<String, dynamic> body) async {
    final resp = await http.post(_uri(path), headers: headers(jsonBody: true), body: jsonEncode(body));
    return _decode(resp);
  }

  Future<Map<String, dynamic>> patchJson(String path, Map<String, dynamic> body) async {
    final resp = await http.patch(_uri(path), headers: headers(jsonBody: true), body: jsonEncode(body));
    return _decode(resp);
  }

  Future<List<dynamic>> getList(String path) async {
    final resp = await http.get(_uri(path), headers: headers());
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception(_error(resp));
    }
    final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
    if (decoded is List) return decoded;
    throw Exception('Expected list response');
  }

  Map<String, dynamic> _decode(http.Response resp) {
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception(_error(resp));
    }
    final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
    if (decoded is Map<String, dynamic>) return decoded;
    return {'data': decoded};
  }

  String _error(http.Response resp) {
    try {
      final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
      if (decoded is Map && decoded['error'] != null) return decoded['error'].toString();
    } catch (_) {}
    return 'HTTP ${resp.statusCode}';
  }
}
