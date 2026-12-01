import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class StoreApi {
  StoreApi({http.Client? client}) : _client = client ?? http.Client();

  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000',
  );

  final http.Client _client;
  String? token;
  String? _refreshToken;
  Future<void>? _refreshing;

  Map<String, String> get _headers => {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
  };

  // The demo uses bearer tokens. Persist locally for reloads; production deployments
  // can choose the package's cookie/session modes instead of browser token storage.
  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    token = prefs.getString('edit_access_token');
    _refreshToken = prefs.getString('edit_refresh_token');
  }

  Future<void> saveSession() async {
    final prefs = await SharedPreferences.getInstance();
    if (token == null) {
      await prefs.remove('edit_access_token');
      await prefs.remove('edit_refresh_token');
    } else {
      await prefs.setString('edit_access_token', token!);
      if (_refreshToken != null) {
        await prefs.setString('edit_refresh_token', _refreshToken!);
      } else {
        // A sliding credential must not retain another mode's refresh token.
        await prefs.remove('edit_refresh_token');
      }
    }
  }

  Future<void> signOut() async {
    try {
      if (token != null) {
        await _request(
          'POST',
          '/api/v1/auth/token/revoke',
          body: {'token': _refreshToken ?? token},
          allowRefresh: false,
        );
      }
    } catch (_) {
      /* Local sign-out must still succeed if the network is down. */
    }
    token = null;
    _refreshToken = null;
    await saveSession();
  }

  Future<dynamic> request(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? body,
  }) => _request(method, '/api/v1/$path', query: query, body: body);

  Future<Map<String, dynamic>> renewSession() async {
    await _refresh();
    return {'renewed': true, 'message': 'Your current session was refreshed.'};
  }

  Future<dynamic> at(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? body,
  }) => _request(method, path, query: query, body: body);

  Future<void> acceptCredentials(dynamic result) async {
    if (result is! Map) return;
    final credentials = result['credentials'] ?? result;
    if (credentials is Map &&
        credentials['access_token'] is String &&
        '${credentials['access_token']}'.isNotEmpty) {
      token = credentials['access_token'] as String;
      _refreshToken = credentials['refresh_token'] as String?;
      await saveSession();
    }
  }

  Future<dynamic> upload(String path, String name, Uint8List bytes) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/api/v1/$path'),
    );
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    request.files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: name),
    );
    final response = await http.Response.fromStream(
      await _client.send(request),
    );
    final data = jsonDecode(response.body);
    if (response.statusCode >= 300) {
      throw StoreApiException(
        '${data['errors'] ?? data['detail'] ?? 'Upload refused'}',
      );
    }
    return data['data'] ?? data;
  }

  Future<Uint8List> download(String path) async {
    final response = await _client.get(
      Uri.parse('$baseUrl/api/v1/$path'),
      headers: _headers,
    );
    if (response.statusCode != 200) {
      throw StoreApiException('Download refused (${response.statusCode}).');
    }
    return response.bodyBytes;
  }

  // Rotating refresh tokens are single-use: concurrent 401 responses share one
  // refresh operation so they never replay the same refresh token independently.
  Future<void> _refresh() async {
    final data = await _request(
      'POST',
      '/api/v1/auth/token/refresh',
      body: {if (_refreshToken != null) 'refresh_token': _refreshToken},
      allowRefresh: false,
    );
    final credentials = data is Map ? (data['credentials'] ?? data) : {};
    token = credentials['access_token'] as String?;
    _refreshToken = credentials['refresh_token'] as String?;
    await saveSession();
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Object? body,
    bool allowRefresh = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    final request = http.Request(method, uri)..headers.addAll(_headers);
    if (body != null) request.body = jsonEncode(body);

    try {
      final response = await http.Response.fromStream(
        await _client.send(request).timeout(const Duration(seconds: 20)),
      );
      final decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
      if (response.statusCode == 401 && allowRefresh && _refreshToken != null) {
        final pending = _refreshing ??= _refresh();
        try {
          await pending;
        } finally {
          if (identical(_refreshing, pending)) _refreshing = null;
        }
        return await _request(
          method,
          path,
          query: query,
          body: body,
          allowRefresh: false,
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = decoded is Map<String, dynamic>
            ? (decoded['errors'] is List &&
                      (decoded['errors'] as List).isNotEmpty
                  ? (decoded['errors'] as List).join(' ')
                  : decoded['detail'] ??
                        decoded['message'] ??
                        decoded['title'] ??
                        'Request failed')
            : 'Request failed';
        throw StoreApiException('$message', statusCode: response.statusCode);
      }
      if (path == '/graphql') return decoded;
      return decoded is Map<String, dynamic>
          ? (decoded.containsKey('data') ? decoded['data'] : decoded)
          : decoded;
    } on StoreApiException {
      rethrow;
    } catch (error) {
      throw StoreApiException('Could not reach the API at $baseUrl: $error');
    }
  }

  Future<List<Map<String, dynamic>>> products({
    String search = '',
    String? category,
    String sort = 'popular',
  }) async {
    final data = await _request(
      'GET',
      '/api/v1/shop/products',
      query: {
        'limit': '24',
        'sort': sort,
        if (search.trim().isNotEmpty) 'search': search.trim(),
        if (category != null && category.isNotEmpty) 'category': category,
      },
    );
    final rows = data is Map<String, dynamic> ? data['items'] : data;
    return rows is List
        ? rows
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList()
        : <Map<String, dynamic>>[];
  }

  Future<List<Map<String, dynamic>>> categories() async {
    final data = await _request('GET', '/api/v1/shop/categories');
    return _asRows(data);
  }

  Future<List<Map<String, dynamic>>> brands() async {
    final data = await _request('GET', '/api/v1/shop/brands');
    return _asRows(data);
  }

  Future<Map<String, dynamic>> product(String slug) async {
    final data = await _request('GET', '/api/v1/shop/products/$slug');
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> login(String identifier, String password) async {
    final data = await _request(
      'POST',
      '/api/v1/auth/password/login',
      body: {'identifier': identifier, 'password': password},
    );
    final result = Map<String, dynamic>.from(data as Map);
    final credentials = result['credentials'];
    if (credentials is Map && credentials['access_token'] is String) {
      token = credentials['access_token'] as String;
      _refreshToken = credentials['refresh_token'] as String?;
    } else if (result['access_token'] is String) {
      token = result['access_token'] as String;
    }
    await saveSession();
    return result;
  }

  Future<Map<String, dynamic>> cart() async {
    final data = await _request('GET', '/api/v1/shop/cart');
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> addToCart(
    String product, {
    int quantity = 1,
    String? variant,
    String? offer,
  }) async => Map<String, dynamic>.from(
    await _request(
      'POST',
      '/api/v1/shop/cart/items',
      body: {
        'product': product,
        'quantity': quantity,
        'variant': ?variant,
        'offer': ?offer,
      },
    ) as Map,
  );

  Future<void> likeProduct(String slug, bool like) async {
    await _request(like ? 'PUT' : 'DELETE', '/api/v1/shop/products/$slug/like');
  }

  Future<Map<String, dynamic>> setQuantity(String itemId, int quantity) async =>
      Map<String, dynamic>.from(
        await _request(
          'PATCH',
          '/api/v1/shop/cart/items/$itemId',
          body: {'quantity': quantity},
        ) as Map,
      );

  Future<List<Map<String, dynamic>>> addresses() async =>
      _asRows(await _request('GET', '/api/v1/shop/addresses'));

  Future<List<Map<String, dynamic>>> shippingMethods() async =>
      _asRows(await _request('GET', '/api/v1/shop/shipping-methods'));

  Future<Map<String, dynamic>> previewCoupon(String code) async =>
      Map<String, dynamic>.from(
        await _request('POST', '/api/v1/shop/cart/coupon', body: {'code': code})
            as Map,
      );

  Future<Map<String, dynamic>> checkout({
    required String address,
    required String shippingMethod,
    String? coupon,
  }) async => Map<String, dynamic>.from(
    await _request(
      'POST',
      '/api/v1/shop/checkout',
      body: {
        'address': address,
        'shipping_method': shippingMethod,
        if (coupon != null && coupon.isNotEmpty) 'coupon': coupon,
      },
    ) as Map,
  );

  // Customer sections share the authenticated request pipeline and error handling.
  Future<dynamic> customerData(String path) => _request('GET', '/api/v1/$path');

  Future<List<Map<String, dynamic>>> orders() async =>
      _asRows(await _request('GET', '/api/v1/shop/orders'));

  static List<Map<String, dynamic>> _asRows(dynamic data) {
    final rows = data is Map<String, dynamic>
        ? (data['items'] ?? data['results'])
        : data;
    return rows is List
        ? rows
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList()
        : <Map<String, dynamic>>[];
  }
}

class StoreApiException implements Exception {
  const StoreApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}
