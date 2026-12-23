import 'package:shared_preferences/shared_preferences.dart';
import '../models/deviation.dart';

class StoredCredentials {
  final String? clientId;
  final String? clientSecret;
  final String? accessToken;
  final String? refreshToken;
  final int? expiresAtMs;
  final bool isUserAuth;

  const StoredCredentials({
    this.clientId,
    this.clientSecret,
    this.accessToken,
    this.refreshToken,
    this.expiresAtMs,
    this.isUserAuth = false,
  });

  bool get hasClientKeys =>
      (clientId ?? '').isNotEmpty && (clientSecret ?? '').isNotEmpty;

  DeviantAuthTokens? toTokens() {
    if ((accessToken ?? '').isEmpty || expiresAtMs == null) return null;
    return DeviantAuthTokens(
      accessToken: accessToken!,
      refreshToken: refreshToken,
      expiresAt: DateTime.fromMillisecondsSinceEpoch(expiresAtMs!),
      isUserAuth: isUserAuth,
    );
  }
}

class StorageService {
  static const _kClientId = 'da_client_id';
  static const _kClientSecret = 'da_client_secret';
  static const _kAccessToken = 'da_access_token';
  static const _kRefreshToken = 'da_refresh_token';
  static const _kExpiresAt = 'da_expires_at_ms';
  static const _kIsUserAuth = 'da_is_user_auth';
  static const _kMatureContent = 'da_mature_content';
  static const _kSavedDeviations = 'da_saved_deviations';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get _instance async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<StoredCredentials> loadCredentials() async {
    final p = await _instance;
    return StoredCredentials(
      clientId: p.getString(_kClientId),
      clientSecret: p.getString(_kClientSecret),
      accessToken: p.getString(_kAccessToken),
      refreshToken: p.getString(_kRefreshToken),
      expiresAtMs: p.getInt(_kExpiresAt),
      isUserAuth: p.getBool(_kIsUserAuth) ?? false,
    );
  }

  Future<void> saveClientKeys({
    required String clientId,
    required String clientSecret,
  }) async {
    final p = await _instance;
    await p.setString(_kClientId, clientId.trim());
    await p.setString(_kClientSecret, clientSecret.trim());
  }

  Future<void> saveTokens(DeviantAuthTokens tokens) async {
    final p = await _instance;
    await p.setString(_kAccessToken, tokens.accessToken);
    if (tokens.refreshToken != null && tokens.refreshToken!.isNotEmpty) {
      await p.setString(_kRefreshToken, tokens.refreshToken!);
    } else {
      await p.remove(_kRefreshToken);
    }
    await p.setInt(_kExpiresAt, tokens.expiresAt.millisecondsSinceEpoch);
    await p.setBool(_kIsUserAuth, tokens.isUserAuth);
  }

  Future<void> clearTokensOnly() async {
    final p = await _instance;
    await p.remove(_kAccessToken);
    await p.remove(_kRefreshToken);
    await p.remove(_kExpiresAt);
    await p.remove(_kIsUserAuth);
  }

  Future<void> clearAllCredentials() async {
    final p = await _instance;
    await p.remove(_kClientId);
    await p.remove(_kClientSecret);
    await clearTokensOnly();
  }

  Future<bool> loadMatureContent() async {
    final p = await _instance;
    return p.getBool(_kMatureContent) ?? false;
  }

  Future<void> saveMatureContent(bool enabled) async {
    final p = await _instance;
    await p.setBool(_kMatureContent, enabled);
  }

  Future<List<Deviation>> loadSavedDeviations() async {
    final p = await _instance;
    final rawList = p.getStringList(_kSavedDeviations) ?? const [];
    final items = <Deviation>[];
    for (final raw in rawList) {
      try {
        items.add(Deviation.fromRawJson(raw));
      } catch (_) {
        // Skip malformed legacy entries.
      }
    }
    return items;
  }

  Future<void> saveSavedDeviations(List<Deviation> items) async {
    final p = await _instance;
    // Cap saved items to keep SharedPreferences lightweight on Wear OS.
    final capped = items.take(60).map((e) => e.toRawJson()).toList();
    await p.setStringList(_kSavedDeviations, capped);
  }
}
