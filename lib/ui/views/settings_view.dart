import 'package:flutter/material.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/watch_helpers.dart';
import 'setup_view.dart';

class SettingsView extends StatelessWidget {
  final AppController controller;

  const SettingsView({super.key, required this.controller});

  Future<void> _showUserTokenDialog(BuildContext context) async {
    final accessCtrl = TextEditingController();
    final refreshCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: DaTheme.surface,
        title: const Text(
          'Kullanıcı OAuth2',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Koleksiyon/Favori senkronizasyonu için kullanıcı tokenı gir.',
                style: TextStyle(fontSize: 9.8, color: DaTheme.textSecondary),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: accessCtrl,
                style: const TextStyle(fontSize: 11),
                decoration: const InputDecoration(labelText: 'Access Token'),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: refreshCtrl,
                style: const TextStyle(fontSize: 11),
                decoration: const InputDecoration(
                  labelText: 'Refresh Token (opsiyonel)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () async {
              final ok = await controller.connectWithUserToken(
                accessToken: accessCtrl.text,
                refreshToken: refreshCtrl.text,
              );
              if (ctx.mounted) {
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok ? 'Kullanıcı hesabı bağlandı.' : 'Token geçersiz.',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                );
              }
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userLabel = controller.currentUser?.username ??
        (controller.isUserAuth ? 'Kullanıcı bağlı' : 'App-only (Client Creds)');

    return BezelScrollList(
      children: [
        WatchHeader(
          title: 'Ayarlar',
          subtitle: controller.isConnected ? 'OAuth2 Aktif' : 'Bağlı değil',
        ),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: DaTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: DaTheme.border, width: 0.8),
          ),
          child: Row(
            children: [
              Icon(
                controller.isUserAuth
                    ? Icons.verified_user_rounded
                    : Icons.key_rounded,
                size: 16,
                color: DaTheme.greenBright,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      userLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'ID: ${controller.clientId ?? "-"}',
                      style: const TextStyle(
                        fontSize: 9.5,
                        color: DaTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Material(
          color: DaTheme.surface,
          borderRadius: BorderRadius.circular(16),
          child: SwitchListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 10),
            title: const Text(
              '18+ İçerik',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
            activeThumbColor: DaTheme.green,
            value: controller.matureContent,
            onChanged: controller.setMatureContent,
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () async {
            final ok = await controller.syncFromServer();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    ok
                        ? 'da.example.com üzerinden güncellendi.'
                        : (controller.authError ?? 'Aktarım başarısız.'),
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              );
            }
          },
          icon: const Icon(Icons.sync_rounded, size: 14),
          label: const Text('Sunucudan Aktar'),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => SetupView(
                controller: controller,
                allowCancel: true,
              ),
            ),
          ),
          icon: const Icon(Icons.edit_rounded, size: 14),
          label: const Text('API Anahtarlarını Düzenle'),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () => _showUserTokenDialog(context),
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 14),
          label: const Text('Kullanıcı Tokenı Ekle'),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: () async {
            await controller.clearImageCache();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Görsel önbellek temizlendi.',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
              );
            }
          },
          icon: const Icon(Icons.cleaning_services_rounded, size: 14),
          label: const Text('Önbelleği Temizle'),
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: DaTheme.danger,
            side: const BorderSide(color: DaTheme.danger, width: 0.7),
          ),
          onPressed: controller.disconnect,
          icon: const Icon(Icons.logout_rounded, size: 14),
          label: const Text('Çıkış / Bağlantıyı Kes'),
        ),
      ],
    );
  }
}
