import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/deviation.dart';

class DeviantArtApiException implements Exception {
  final int statusCode;
  final String error;
  final String description;

  const DeviantArtApiException({
    required this.statusCode,
    required this.error,
    required this.description,
  });

  bool get isUnauthorized => statusCode == 401 || error == 'invalid_token';

  @override
  String toString() => description.isNotEmpty ? description : error;
}

/// Official DeviantArt OAuth2 REST API v1 client.
/// Docs: https://www.deviantart.com/developers/
class DeviantArtApi {
  static const String _oauthBase = 'https://www.deviantart.com/oauth2';
  static const String _apiBase = 'https://www.deviantart.com/api/v1/oauth2';
  static const Duration _timeout = Duration(seconds: 15);

  final http.Client _client;
  DeviantAuthTokens? _tokens;
  String? _clientId;
  String? _clientSecret;

  DeviantArtApi({http.Client? client}) : _client = client ?? http.Client();

  DeviantAuthTokens? get tokens => _tokens;
  bool get hasToken => _tokens != null && _tokens!.accessToken.isNotEmpty;
  bool get isUserAuth => _tokens?.isUserAuth ?? false;

  void configure({
    String? clientId,
    String? clientSecret,
    DeviantAuthTokens? tokens,
  }) {
    _clientId = clientId?.trim();
    _clientSecret = clientSecret?.trim();
    _tokens = tokens;
  }

  void clearSession() {
    _tokens = null;
  }

  /// Obtain an app-only token using `grant_type=client_credentials`.
  Future<DeviantAuthTokens> authenticateClientCredentials({
    required String clientId,
    required String clientSecret,
  }) async {
    final uri = Uri.parse('$_oauthBase/token');
    final response = await _client
        .post(
          uri,
          headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
          body: {
            'grant_type': 'client_credentials',
            'client_id': clientId.trim(),
            'client_secret': clientSecret.trim(),
          },
        )
        .timeout(_timeout);

    final data = _decodeJson(response);
    final expiresIn = (data['expires_in'] is num)
        ? (data['expires_in'] as num).toInt()
        : 3600;
    final token = (data['access_token'] ?? '').toString();
    if (token.isEmpty) {
      throw const DeviantArtApiException(
        statusCode: 400,
        error: 'missing_token',
        description: 'OAuth2 yanitinda access_token bulunamadi.',
      );
    }

    final authTokens = DeviantAuthTokens(
      accessToken: token,
      expiresAt: DateTime.now().add(Duration(seconds: expiresIn)),
      isUserAuth: false,
    );
    _clientId = clientId.trim();
    _clientSecret = clientSecret.trim();
    _tokens = authTokens;
    return authTokens;
  }

  /// Refresh a user OAuth2 token using `grant_type=refresh_token`.
  Future<DeviantAuthTokens> refreshUserToken(String refreshToken) async {
    if ((_clientId ?? '').isEmpty || (_clientSecret ?? '').isEmpty) {
      throw const DeviantArtApiException(
        statusCode: 401,
        error: 'missing_client',
        description: 'Client ID veya Secret tanimli degil.',
      );
    }

    final uri = Uri.parse('$_oauthBase/token');
    final response = await _client
        .post(
          uri,
          headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
          body: {
            'grant_type': 'refresh_token',
            'client_id': _clientId!,
            'client_secret': _clientSecret!,
            'refresh_token': refreshToken,
          },
        )
        .timeout(_timeout);

    final data = _decodeJson(response);
    final expiresIn = (data['expires_in'] is num)
        ? (data['expires_in'] as num).toInt()
        : 3600;
    final accessToken = (data['access_token'] ?? '').toString();
    final newRefresh = data['refresh_token']?.toString() ?? refreshToken;

    final authTokens = DeviantAuthTokens(
      accessToken: accessToken,
      refreshToken: newRefresh,
      expiresAt: DateTime.now().add(Duration(seconds: expiresIn)),
      isUserAuth: true,
    );
    _tokens = authTokens;
    return authTokens;
  }

  /// Exchange an authorization code for user-scoped tokens.
  Future<DeviantAuthTokens> exchangeAuthorizationCode({
    required String clientId,
    required String clientSecret,
    required String code,
    required String redirectUri,
  }) async {
    final uri = Uri.parse('$_oauthBase/token');
    final response = await _client
        .post(
          uri,
          headers: const {'Content-Type': 'application/x-www-form-urlencoded'},
          body: {
            'grant_type': 'authorization_code',
            'client_id': clientId.trim(),
            'client_secret': clientSecret.trim(),
            'code': code.trim(),
            'redirect_uri': redirectUri.trim(),
          },
        )
        .timeout(_timeout);

    final data = _decodeJson(response);
    final expiresIn = (data['expires_in'] is num)
        ? (data['expires_in'] as num).toInt()
        : 3600;
    final accessToken = (data['access_token'] ?? '').toString();
    final refreshToken = data['refresh_token']?.toString();

    final authTokens = DeviantAuthTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiresAt: DateTime.now().add(Duration(seconds: expiresIn)),
      isUserAuth: true,
    );
    _clientId = clientId.trim();
    _clientSecret = clientSecret.trim();
    _tokens = authTokens;
    return authTokens;
  }

  /// Verify token health with `/placebo`.
  Future<bool> checkPlacebo() async {
    try {
      final data = await _get('/placebo');
      return data['status'] == 'success';
    } catch (_) {
      return false;
    }
  }

  /// GET /browse/home
  Future<DeviationPage> browseHome({
    String? query,
    int offset = 0,
    int limit = 12,
    bool matureContent = false,
  }) async {
    return _fetchDeviationPage('/browse/home', {
      if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      'offset': offset.toString(),
      'limit': limit.toString(),
      'mature_content': matureContent.toString(),
    });
  }

  /// GET /browse/newest (fallback to /browse/home since DA deprecated /browse/newest)
  Future<DeviationPage> browseNewest({
    String? query,
    int offset = 0,
    int limit = 12,
    bool matureContent = false,
  }) async {
    return browseHome(
      query: query,
      offset: offset,
      limit: limit,
      matureContent: matureContent,
    );
  }

  /// GET /browse/popular (fallback to /browse/home since DA deprecated /browse/popular)
  Future<DeviationPage> browsePopular({
    String? query,
    String timeRange = '1week',
    int offset = 0,
    int limit = 12,
    bool matureContent = false,
  }) async {
    return browseHome(
      query: query,
      offset: offset,
      limit: limit,
      matureContent: matureContent,
    );
  }

  /// GET /browse/dailydeviations
  Future<List<Deviation>> browseDailyDeviations({
    bool matureContent = false,
  }) async {
    final data = await _get('/browse/dailydeviations', {
      'mature_content': matureContent.toString(),
    });
    return _parseDeviationList(data['results']);
  }

  /// GET /browse/tags
  Future<DeviationPage> browseTag({
    required String tag,
    int offset = 0,
    int limit = 12,
    bool matureContent = false,
  }) async {
    final cleanTag = tag.trim().replaceAll('#', '').replaceAll(' ', '');
    return _fetchDeviationPage('/browse/tags', {
      'tag': cleanTag,
      'offset': offset.toString(),
      'limit': limit.toString(),
      'mature_content': matureContent.toString(),
    });
  }

  /// GET /gallery/all?username=...
  Future<DeviationPage> getUserGallery({
    required String username,
    int offset = 0,
    int limit = 12,
    bool matureContent = false,
  }) async {
    return _fetchDeviationPage('/gallery/all', {
      'username': username.trim(),
      'offset': offset.toString(),
      'limit': limit.toString(),
      'mature_content': matureContent.toString(),
    });
  }

  /// GET /user/profile/{username}
  Future<DeviantUserProfile> getUserProfile(String username) async {
    final safe = Uri.encodeComponent(username.trim());
    final data = await _get('/user/profile/$safe');
    return DeviantUserProfile.fromJson(data);
  }

  /// GET /deviation/{deviationId}
  Future<Deviation> getDeviation(String deviationId) async {
    final safe = Uri.encodeComponent(deviationId);
    final data = await _get('/deviation/$safe');
    return Deviation.fromJson(data);
  }

  /// GET /deviation/metadata
  Future<DeviationMetadata?> getDeviationMetadata(String deviationId) async {
    final data = await _get('/deviation/metadata', {
      'deviationids[]': deviationId,
      'ext_submission': 'false',
      'ext_camera': 'false',
      'ext_stats': 'false',
    });
    final list = data['metadata'];
    if (list is List && list.isNotEmpty && list.first is Map<String, dynamic>) {
      return DeviationMetadata.fromJson(list.first as Map<String, dynamic>);
    }
    return null;
  }

  /// GET /user/whoami (requires user OAuth2 token)
  Future<DeviantAuthor> getWhoAmI() async {
    final data = await _get('/user/whoami');
    return DeviantAuthor.fromJson(data);
  }

  /// GET /collections/all (requires user OAuth2 token)
  Future<DeviationPage> getUserFavourites({
    int offset = 0,
    int limit = 12,
    bool matureContent = false,
  }) async {
    return _fetchDeviationPage('/collections/all', {
      'offset': offset.toString(),
      'limit': limit.toString(),
      'mature_content': matureContent.toString(),
    });
  }

  /// POST /collections/fave (requires user OAuth2 token with `collection` scope)
  Future<int> faveDeviation(String deviationId) async {
    final data = await _post('/collections/fave', {
      'deviationid': deviationId,
    });
    return (data['favourites'] is num) ? (data['favourites'] as num).toInt() : 0;
  }

  /// POST /collections/unfave (requires user OAuth2 token with `collection` scope)
  Future<int> unfaveDeviation(String deviationId) async {
    final data = await _post('/collections/unfave', {
      'deviationid': deviationId,
    });
    return (data['favourites'] is num) ? (data['favourites'] as num).toInt() : 0;
  }

  Future<DeviationPage> _fetchDeviationPage(
    String path,
    Map<String, String> query,
  ) async {
    final data = await _get(path, query);
    final results = _parseDeviationList(data['results']);
    final hasMore = data['has_more'] == true;
    final nextOffset = (data['next_offset'] is num)
        ? (data['next_offset'] as num).toInt()
        : null;
    return DeviationPage(
      results: results,
      hasMore: hasMore,
      nextOffset: nextOffset,
    );
  }

  List<Deviation> _parseDeviationList(dynamic raw) {
    if (raw is! List) return const [];
    final items = <Deviation>[];
    for (final entry in raw) {
      if (entry is Map<String, dynamic>) {
        final dev = Deviation.fromJson(entry);
        if (dev.deviationId.isNotEmpty) {
          items.add(dev);
        }
      }
    }
    return items;
  }

  Future<void> _ensureValidToken() async {
    if (_tokens == null) {
      if ((_clientId ?? '').isNotEmpty && (_clientSecret ?? '').isNotEmpty) {
        await authenticateClientCredentials(
          clientId: _clientId!,
          clientSecret: _clientSecret!,
        );
        return;
      }
      throw const DeviantArtApiException(
        statusCode: 401,
        error: 'not_authenticated',
        description: 'DeviantArt OAuth2 baglantisi yapilmadi.',
      );
    }

    if (_tokens!.isExpired) {
      if (_tokens!.isUserAuth && (_tokens!.refreshToken ?? '').isNotEmpty) {
        await refreshUserToken(_tokens!.refreshToken!);
      } else if ((_clientId ?? '').isNotEmpty &&
          (_clientSecret ?? '').isNotEmpty) {
        await authenticateClientCredentials(
          clientId: _clientId!,
          clientSecret: _clientSecret!,
        );
      }
    }
  }

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, String>? query,
    bool retried = false,
  ]) async {
    await _ensureValidToken();
    final uri = Uri.parse('$_apiBase$path').replace(
      queryParameters: (query == null || query.isEmpty) ? null : query,
    );
    final response = await _client
        .get(
          uri,
          headers: {
            'Authorization': 'Bearer ${_tokens!.accessToken}',
            'User-Agent': 'DALiteWearOS/1.0',
          },
        )
        .timeout(_timeout);

    if (response.statusCode == 401 && !retried) {
      await _handleUnauthorizedRetry();
      return _get(path, query, true);
    }
    return _decodeJson(response);
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, String> body, {
    bool retried = false,
  }) async {
    await _ensureValidToken();
    final uri = Uri.parse('$_apiBase$path');
    final response = await _client
        .post(
          uri,
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded',
            'Authorization': 'Bearer ${_tokens!.accessToken}',
            'User-Agent': 'DALiteWearOS/1.0',
          },
          body: body,
        )
        .timeout(_timeout);

    if (response.statusCode == 401 && !retried) {
      await _handleUnauthorizedRetry();
      return _post(path, body, retried: true);
    }
    return _decodeJson(response);
  }

  Future<void> _handleUnauthorizedRetry() async {
    if (_tokens?.isUserAuth == true &&
        (_tokens?.refreshToken ?? '').isNotEmpty) {
      await refreshUserToken(_tokens!.refreshToken!);
    } else if ((_clientId ?? '').isNotEmpty && (_clientSecret ?? '').isNotEmpty) {
      await authenticateClientCredentials(
        clientId: _clientId!,
        clientSecret: _clientSecret!,
      );
    }
  }

  Map<String, dynamic> _decodeJson(http.Response response) {
    Map<String, dynamic> decoded;
    try {
      final raw = jsonDecode(response.body);
      decoded = raw is Map<String, dynamic> ? raw : <String, dynamic>{};
    } catch (_) {
      decoded = <String, dynamic>{};
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw DeviantArtApiException(
        statusCode: response.statusCode,
        error: (decoded['error'] ?? 'http_${response.statusCode}').toString(),
        description: (decoded['error_description'] ??
                'HTTP ${response.statusCode} hatasi olustu.')
            .toString(),
      );
    }
    if (decoded.containsKey('error') && decoded['error'] != null) {
      throw DeviantArtApiException(
        statusCode: response.statusCode,
        error: decoded['error'].toString(),
        description: (decoded['error_description'] ?? decoded['error']).toString(),
      );
    }
    return decoded;
  }

  void dispose() {
    _client.close();
  }
}
