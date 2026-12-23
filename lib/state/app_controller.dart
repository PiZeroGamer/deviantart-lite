import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../models/deviation.dart';
import '../services/deviantart_api.dart';
import '../services/storage_service.dart';

enum FeedKind {
  home('Öne Çıkan'),
  daily('Günün'),
  digitalart('Dijital'),
  anime('Anime');

  final String label;
  const FeedKind(this.label);
}

enum AuthStatus {
  initializing,
  unconfigured,
  connecting,
  connected,
  error,
}

class AppController extends ChangeNotifier {
  static const String defaultSyncServer = 'https://da.example.com';

  final DeviantArtApi api = DeviantArtApi();
  final StorageService storage = StorageService();

  AuthStatus authStatus = AuthStatus.initializing;
  String? authError;
  String? clientId;
  String? clientSecret;
  DeviantAuthor? currentUser;

  bool matureContent = false;
  FeedKind activeFeed = FeedKind.home;

  List<Deviation> feedItems = const [];
  bool isLoadingFeed = false;
  bool isLoadingMore = false;
  bool hasMoreFeed = false;
  int _nextOffset = 0;
  String? feedError;

  // Search state
  List<Deviation> searchResults = const [];
  bool isSearching = false;
  bool searchHasMore = false;
  int _searchNextOffset = 0;
  String activeSearchQuery = '';
  bool activeSearchIsTag = false;
  String? searchError;

  // Saved / Favourites state
  List<Deviation> savedItems = [];
  List<Deviation> apiFavourites = [];
  bool isLoadingFavourites = false;

  bool get isUserAuth => api.isUserAuth;
  bool get isConnected => authStatus == AuthStatus.connected;

  Future<void> init() async {
    try {
      matureContent = await storage.loadMatureContent();
      savedItems = await storage.loadSavedDeviations();
      final creds = await storage.loadCredentials();
      clientId = creds.clientId;
      clientSecret = creds.clientSecret;

      if (!creds.hasClientKeys) {
        authStatus = AuthStatus.unconfigured;
        notifyListeners();
        return;
      }

      final tokens = creds.toTokens();
      api.configure(
        clientId: creds.clientId,
        clientSecret: creds.clientSecret,
        tokens: tokens,
      );

      authStatus = AuthStatus.connecting;
      notifyListeners();

      if (tokens == null || tokens.isExpired) {
        if (tokens != null &&
            tokens.isUserAuth &&
            (tokens.refreshToken ?? '').isNotEmpty) {
          final refreshed = await api.refreshUserToken(tokens.refreshToken!);
          await storage.saveTokens(refreshed);
        } else {
          final fresh = await api.authenticateClientCredentials(
            clientId: creds.clientId!,
            clientSecret: creds.clientSecret!,
          );
          await storage.saveTokens(fresh);
        }
      }

      if (api.isUserAuth) {
        try {
          currentUser = await api.getWhoAmI();
        } catch (_) {
          // Non-fatal if user scope doesn't include basic userinfo.
        }
      }

      authStatus = AuthStatus.connected;
      authError = null;
      notifyListeners();

      await loadFeed(refresh: true);
    } on DeviantArtApiException catch (e) {
      authStatus = AuthStatus.error;
      authError = e.toString();
      notifyListeners();
    } catch (e) {
      authStatus = AuthStatus.error;
      authError = 'Baglanti hatasi: $e';
      notifyListeners();
    }
  }

  /// Pull OAuth2 credentials & tokens from the DA Lite sync server.
  Future<bool> syncFromServer([String serverUrl = defaultSyncServer]) async {
    authStatus = AuthStatus.connecting;
    authError = null;
    notifyListeners();

    try {
      final base = serverUrl.trim().replaceAll(RegExp(r'/+$'), '');
      final uri = Uri.parse('$base/api/auth');
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Sunucu HTTP ${response.statusCode}');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data['ok'] != true) {
        throw Exception((data['error'] ?? 'Sunucu hatasi').toString());
      }

      final cid = (data['clientId'] ?? '').toString().trim();
      final csec = (data['clientSecret'] ?? '').toString().trim();
      final access = (data['accessToken'] ?? '').toString().trim();
      final refresh = (data['refreshToken'] ?? '').toString().trim();
      final expMs = (data['expiresAtMs'] is num)
          ? (data['expiresAtMs'] as num).toInt()
          : 0;
      final userAuth = data['isUserAuth'] == true;

      if (cid.isEmpty || csec.isEmpty) {
        throw Exception(
          'Sunucuda henüz Client ID / Secret kayıtlı değil.',
        );
      }

      clientId = cid;
      clientSecret = csec;
      await storage.saveClientKeys(clientId: cid, clientSecret: csec);

      DeviantAuthTokens tokens;
      if (access.isNotEmpty &&
          expMs > DateTime.now().millisecondsSinceEpoch + 60000) {
        tokens = DeviantAuthTokens(
          accessToken: access,
          refreshToken: refresh.isEmpty ? null : refresh,
          expiresAt: DateTime.fromMillisecondsSinceEpoch(expMs),
          isUserAuth: userAuth,
        );
        api.configure(clientId: cid, clientSecret: csec, tokens: tokens);
      } else {
        tokens = await api.authenticateClientCredentials(
          clientId: cid,
          clientSecret: csec,
        );
      }

      await storage.saveTokens(tokens);
      if (tokens.isUserAuth) {
        try {
          currentUser = await api.getWhoAmI();
        } catch (_) {}
      } else {
        currentUser = null;
      }

      authStatus = AuthStatus.connected;
      authError = null;
      notifyListeners();
      await loadFeed(refresh: true);
      return true;
    } catch (e) {
      authStatus = AuthStatus.error;
      authError = 'Aktarım hatası: $e';
      notifyListeners();
      return false;
    }
  }

  /// Connect using official DeviantArt OAuth2 `client_credentials`.
  Future<bool> connectWithClientCredentials({
    required String newClientId,
    required String newClientSecret,
  }) async {
    authStatus = AuthStatus.connecting;
    authError = null;
    notifyListeners();

    try {
      final tokens = await api.authenticateClientCredentials(
        clientId: newClientId,
        clientSecret: newClientSecret,
      );
      clientId = newClientId.trim();
      clientSecret = newClientSecret.trim();
      currentUser = null;

      await storage.saveClientKeys(
        clientId: clientId!,
        clientSecret: clientSecret!,
      );
      await storage.saveTokens(tokens);

      authStatus = AuthStatus.connected;
      notifyListeners();
      await loadFeed(refresh: true);
      return true;
    } on DeviantArtApiException catch (e) {
      authStatus = AuthStatus.error;
      authError = e.toString();
      notifyListeners();
      return false;
    } catch (e) {
      authStatus = AuthStatus.error;
      authError = 'Baglanilamadi: $e';
      notifyListeners();
      return false;
    }
  }

  /// Upgrade session with a user OAuth2 access/refresh token (for real Fave/Collections).
  Future<bool> connectWithUserToken({
    required String accessToken,
    String? refreshToken,
    int expiresInSeconds = 3600,
  }) async {
    try {
      final tokens = DeviantAuthTokens(
        accessToken: accessToken.trim(),
        refreshToken:
            (refreshToken ?? '').trim().isEmpty ? null : refreshToken!.trim(),
        expiresAt: DateTime.now().add(Duration(seconds: expiresInSeconds)),
        isUserAuth: true,
      );
      api.configure(
        clientId: clientId,
        clientSecret: clientSecret,
        tokens: tokens,
      );
      final ok = await api.checkPlacebo();
      if (!ok) {
        throw const DeviantArtApiException(
          statusCode: 401,
          error: 'invalid_token',
          description: 'Gecersiz kullanici tokeni.',
        );
      }
      await storage.saveTokens(tokens);
      try {
        currentUser = await api.getWhoAmI();
      } catch (_) {}
      authStatus = AuthStatus.connected;
      authError = null;
      notifyListeners();
      await loadUserFavourites();
      return true;
    } catch (e) {
      authError = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> disconnect() async {
    api.clearSession();
    await storage.clearAllCredentials();
    clientId = null;
    clientSecret = null;
    currentUser = null;
    feedItems = const [];
    searchResults = const [];
    apiFavourites = [];
    authStatus = AuthStatus.unconfigured;
    authError = null;
    notifyListeners();
  }

  Future<void> setFeed(FeedKind kind) async {
    if (activeFeed == kind && feedItems.isNotEmpty) return;
    activeFeed = kind;
    notifyListeners();
    await loadFeed(refresh: true);
  }

  Future<void> loadFeed({bool refresh = false}) async {
    if (!isConnected) return;
    if (refresh) {
      isLoadingFeed = true;
      feedError = null;
      _nextOffset = 0;
      notifyListeners();
    } else {
      if (isLoadingMore || !hasMoreFeed) return;
      isLoadingMore = true;
      notifyListeners();
    }

    try {
      if (activeFeed == FeedKind.daily) {
        final list =
            await api.browseDailyDeviations(matureContent: matureContent);
        feedItems = list;
        hasMoreFeed = false;
      } else {
        final DeviationPage page;
        switch (activeFeed) {
          case FeedKind.home:
            page = await api.browseHome(
              offset: refresh ? 0 : _nextOffset,
              limit: 12,
              matureContent: matureContent,
            );
          case FeedKind.digitalart:
            page = await api.browseTag(
              tag: 'digitalart',
              offset: refresh ? 0 : _nextOffset,
              limit: 12,
              matureContent: matureContent,
            );
          case FeedKind.anime:
            page = await api.browseTag(
              tag: 'anime',
              offset: refresh ? 0 : _nextOffset,
              limit: 12,
              matureContent: matureContent,
            );
          case FeedKind.daily:
            page = const DeviationPage(results: [], hasMore: false);
        }

        final withImages = page.results.where((d) => d.hasImage).toList();
        feedItems = refresh ? withImages : [...feedItems, ...withImages];
        hasMoreFeed = page.hasMore;
        _nextOffset = page.nextOffset ?? feedItems.length;
      }
      await _persistTokensIfUpdated();
      feedError = null;
    } on DeviantArtApiException catch (e) {
      feedError = e.toString();
    } catch (e) {
      feedError = 'Akis yuklenemedi: $e';
    } finally {
      isLoadingFeed = false;
      isLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> search(String query, {bool isTag = false, bool refresh = true}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty || !isConnected) return;

    activeSearchQuery = trimmed;
    activeSearchIsTag = isTag;
    if (refresh) {
      isSearching = true;
      searchError = null;
      _searchNextOffset = 0;
      notifyListeners();
    } else {
      if (isSearching || !searchHasMore) return;
      isSearching = true;
      notifyListeners();
    }

    try {
      final page = isTag
          ? await api.browseTag(
              tag: trimmed,
              offset: refresh ? 0 : _searchNextOffset,
              limit: 12,
              matureContent: matureContent,
            )
          : await api.browseHome(
              query: trimmed,
              offset: refresh ? 0 : _searchNextOffset,
              limit: 12,
              matureContent: matureContent,
            );
      final withImages = page.results.where((d) => d.hasImage).toList();
      searchResults = refresh ? withImages : [...searchResults, ...withImages];
      searchHasMore = page.hasMore;
      _searchNextOffset = page.nextOffset ?? searchResults.length;
      await _persistTokensIfUpdated();
      searchError = null;
    } catch (e) {
      searchError = e.toString();
    } finally {
      isSearching = false;
      notifyListeners();
    }
  }

  bool isSavedLocally(String deviationId) {
    return savedItems.any((d) => d.deviationId == deviationId);
  }

  Future<void> toggleSaveOrFave(Deviation dev) async {
    // Always keep a fast local bookmark on Wear OS.
    final exists = isSavedLocally(dev.deviationId);
    if (exists) {
      savedItems.removeWhere((d) => d.deviationId == dev.deviationId);
    } else {
      savedItems.insert(0, dev);
    }
    await storage.saveSavedDeviations(savedItems);
    notifyListeners();

    // If user OAuth2 token is active, also sync real DeviantArt favourite!
    if (api.isUserAuth) {
      try {
        if (dev.isFavourited || exists) {
          await api.unfaveDeviation(dev.deviationId);
        } else {
          await api.faveDeviation(dev.deviationId);
        }
      } catch (_) {
        // Keep local bookmark state even if API scope lacks collection write.
      }
    }
  }

  Future<void> loadUserFavourites() async {
    if (!api.isUserAuth) return;
    isLoadingFavourites = true;
    notifyListeners();
    try {
      final page = await api.getUserFavourites(
        limit: 20,
        matureContent: matureContent,
      );
      apiFavourites = page.results.where((d) => d.hasImage).toList();
    } catch (_) {
      apiFavourites = [];
    } finally {
      isLoadingFavourites = false;
      notifyListeners();
    }
  }

  Future<void> setMatureContent(bool enabled) async {
    matureContent = enabled;
    await storage.saveMatureContent(enabled);
    notifyListeners();
    if (isConnected) {
      await loadFeed(refresh: true);
    }
  }

  Future<void> clearImageCache() async {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  }

  Future<void> _persistTokensIfUpdated() async {
    final t = api.tokens;
    if (t != null) {
      await storage.saveTokens(t);
    }
  }

  @override
  void dispose() {
    api.dispose();
    super.dispose();
  }
}
