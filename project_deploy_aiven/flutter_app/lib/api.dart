import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_base_url.dart';
import 'http_client.dart';

final apiBaseUrl = _configuredApiBaseUrl.isNotEmpty
    ? _configuredApiBaseUrl
    : defaultApiBaseUrl();

const _configuredApiBaseUrl = String.fromEnvironment('API_BASE_URL');

class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class MerchApi {
  final http.Client _client = createHttpClient();
  String? _sessionCookie;

  Future<void> restoreSession() async {
    final preferences = await SharedPreferences.getInstance();
    _sessionCookie = preferences.getString('merchbox_session');
  }

  Future<void> _saveSessionCookie() async {
    if (_sessionCookie == null) return;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('merchbox_session', _sessionCookie!);
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final request = http.Request(method, Uri.parse('$apiBaseUrl$path'));
    request.headers['accept'] = 'application/json';
    attachSessionCookie(request, _sessionCookie);
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final streamedResponse = await _client.send(request);
    final response = await http.Response.fromStream(streamedResponse);
    final cookie = sessionCookieFromResponse(response);
    if (cookie != null) {
      _sessionCookie = cookie;
      await _saveSessionCookie();
    }

    final responseText = response.body;
    Map<String, dynamic> result;
    try {
      result = Map<String, dynamic>.from(jsonDecode(responseText) as Map);
    } on FormatException {
      throw const ApiException('Server mengirim respons yang tidak valid.');
    } on TypeError {
      throw const ApiException('Server mengirim respons yang tidak valid.');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        result['message'] as String? ??
            'Permintaan gagal (${response.statusCode}).',
      );
    }
    return result;
  }

  Future<Map<String, dynamic>?> currentUser() async {
    final data = (await _request('GET', '/api/auth/me'))['data'];
    if (data is Map) return Map<String, dynamic>.from(data);
    await _clearStoredSession();
    return null;
  }

  Future<void> _clearStoredSession() async {
    _sessionCookie = null;
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove('merchbox_session');
  }

  Future<List<Map<String, dynamic>>> products() async {
    final data =
        (await _request('GET', '/api/products'))['data'] as List? ?? [];
    return data.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<List<Map<String, dynamic>>> cart() async {
    final data = (await _request('GET', '/api/cart'))['data'] as List? ?? [];
    return data.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<Map<String, dynamic>> login(String email, String password) async {
    await _request(
      'POST',
      '/api/auth/login',
      body: {'email': email, 'password': password},
    );
    final serverUser = await currentUser();
    if (serverUser == null) {
      throw const ApiException(
        'Login berhasil, tetapi sesi tidak tersimpan. Coba lagi.',
      );
    }
    return serverUser;
  }

  Future<Map<String, dynamic>> register(
    String name,
    String email,
    String password,
  ) async {
    await _request(
      'POST',
      '/api/auth/register',
      body: {'name': name, 'email': email, 'password': password},
    );
    final serverUser = await currentUser();
    if (serverUser == null) {
      throw const ApiException(
        'Akun dibuat, tetapi sesi tidak tersimpan. Coba login lagi.',
      );
    }
    return serverUser;
  }

  Future<void> updateCart(int productId, int quantity) async {
    await _request(
      'POST',
      '/api/cart',
      body: {'productId': productId, 'quantity': quantity},
    );
  }

  Future<void> removeCartItem(int productId) async {
    await _request('DELETE', '/api/cart?productId=$productId');
  }

  Future<void> clearCart() async {
    await _request('DELETE', '/api/cart');
  }

  Future<Map<String, dynamic>> createOrder({
    List<Map<String, int>>? items,
    int? productId,
    int? quantity,
  }) {
    return _request(
      'POST',
      '/api/orders',
      body: items == null
          ? {'productId': productId, 'quantity': quantity}
          : {'items': items},
    );
  }

  Future<void> sendRequest(String message) async {
    await _request('POST', '/api/requests', body: {'message': message});
  }

  Future<List<Map<String, dynamic>>> adminProducts() async {
    final data =
        (await _request('GET', '/api/products?admin=1'))['data'] as List? ??
        [];
    return data
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> createProduct(Map<String, dynamic> product) async {
    await _request('POST', '/api/products', body: product);
  }

  Future<void> updateProduct(int id, Map<String, dynamic> product) async {
    await _request('PUT', '/api/products/$id', body: product);
  }

  Future<void> deleteProduct(int id) async {
    await _request('DELETE', '/api/products/$id');
  }

  Future<List<Map<String, dynamic>>> requests() async {
    final data =
        (await _request('GET', '/api/requests'))['data'] as List? ?? [];
    return data
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<void> markRequestRead(int id) async {
    await _request('PATCH', '/api/requests/$id');
  }

  Future<void> deleteRequest(int id) async {
    await _request('DELETE', '/api/requests/$id');
  }

  Future<void> logout() async {
    await _request('POST', '/api/auth/logout');
    await _clearStoredSession();
  }
}
