# DA Lite (DeviantArt for Wear OS)

`ytm-lite` ile aynı hafif mimari felsefesiyle geliştirilmiş, **resmi DeviantArt OAuth2 API v1** kullanan standalone **Wear OS** Flutter uygulaması.

## Özellikler
- **Resmi DeviantArt OAuth2 API v1**: `client_credentials` ile hızlı bağlantı + isteğe bağlı kullanıcı OAuth2 tokenı (`collections/all`, `fave`/`unfave` senkronizasyonu).
- **Wear OS Standalone & AMOLED**: Saf siyah (`#000000`) arayüz, DeviantArt yeşili (`#05CC47`), yuvarlak ekran güvenli boşlukları (`WatchLayout`) ve düşük RAM görsel önbelleği (`10 MB` limit).
- **Akışlar**: Öne Çıkan (`/browse/home`), En Yeni (`/browse/newest`), Günün Eserleri (`/browse/dailydeviations`), Popüler (`/browse/popular`).
- **Arama & Etiketler**: Hızlı etiket çipleri ve serbest arama (`/browse/tags`, `/browse/popular?q=...`).
- **Sanatçı Galerisi**: Sanatçı profili (`/user/profile/{username}`) ve galerisi (`/gallery/all`).
- **Tam Ekran Yakınlaştırma**: `InteractiveViewer` ile pinch-to-zoom, açıklama/etiket alt paneli ve yerel + hesap favori kaydı.

## Kurulum
1. https://www.deviantart.com/developers/apps adresinden bir uygulama oluşturup `Client ID` ve `Client Secret` alın.
2. Proje klasöründe bağımlılıkları yükleyin ve Wear OS cihaz/emülatörde çalıştırın:
   ```bash
   cd deviantart-lite
   flutter pub get
   flutter run
   ```
3. Uygulama ilk açılışında `Client ID` ve `Client Secret` bilgilerinizi girin.
4. (İsteğe bağlı) **Ayarlar > Kullanıcı Tokenı Ekle** üzerinden `access_token` (ve varsa `refresh_token`) girerek gerçek DeviantArt favorilerinizi senkronize edebilirsiniz.

## Gereksinimler
- Wear OS 2.0+ (`minSdk = 26`, standalone uygulama: `com.google.android.wearable.standalone=true`)
- Flutter SDK `>= 3.5.0`
