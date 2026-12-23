import 'package:flutter/material.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/watch_helpers.dart';

/// Clean Galaxy Watch 4 Classic onboarding: one-tap sync pill first, manual entry on demand.
class SetupView extends StatefulWidget {
  final AppController controller;
  final bool allowCancel;

  const SetupView({
    super.key,
    required this.controller,
    this.allowCancel = false,
  });

  @override
  State<SetupView> createState() => _SetupViewState();
}

class _SetupViewState extends State<SetupView> {
  late final TextEditingController _idCtrl;
  late final TextEditingController _secretCtrl;
  bool _showManual = false;
  bool _obscureSecret = true;

  @override
  void initState() {
    super.initState();
    _idCtrl = TextEditingController(text: widget.controller.clientId ?? '');
    _secretCtrl =
        TextEditingController(text: widget.controller.clientSecret ?? '');
    _showManual = widget.allowCancel;
  }

  @override
  void dispose() {
    _idCtrl.dispose();
    _secretCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitManual() async {
    final id = _idCtrl.text.trim();
    final secret = _secretCtrl.text.trim();
    if (id.isEmpty || secret.isEmpty) return;
    final ok = await widget.controller.connectWithClientCredentials(
      newClientId: id,
      newClientSecret: secret,
    );
    if (ok && widget.allowCancel && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final connecting = ctrl.authStatus == AuthStatus.connecting;

    return Scaffold(
      backgroundColor: DaTheme.bg,
      body: BezelScrollList(
        children: [
          Center(
            child: Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                color: DaTheme.greenDim,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.palette_rounded,
                size: 20,
                color: DaTheme.greenBright,
              ),
            ),
          ),
          const SizedBox(height: 6),
          const WatchHeader(
            title: 'DA Lite',
            subtitle: 'Galaxy Watch 4',
          ),
          FilledButton.icon(
            onPressed: connecting
                ? null
                : () async {
                    final ok = await ctrl.syncFromServer();
                    if (ok && widget.allowCancel && context.mounted) {
                      Navigator.of(context).pop();
                    }
                  },
            icon: connecting
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.black,
                    ),
                  )
                : const Icon(Icons.sync_rounded, size: 15),
            label: Text(connecting ? 'Bağlanıyor...' : 'Sunucudan Aktar'),
          ),
          const SizedBox(height: 4),
          const Text(
            'da.example.com',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 9, color: DaTheme.textSecondary),
          ),
          if (ctrl.authError != null) ...[
            const SizedBox(height: 8),
            Text(
              ctrl.authError!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 9.5, color: DaTheme.danger),
            ),
          ],
          const SizedBox(height: 10),
          if (!_showManual)
            OutlinedButton.icon(
              onPressed: () => setState(() => _showManual = true),
              icon: const Icon(Icons.keyboard_rounded, size: 14),
              label: const Text('Manuel Giriş'),
            )
          else ...[
            TextField(
              controller: _idCtrl,
              enabled: !connecting,
              keyboardType: TextInputType.number,
              style: const TextStyle(fontSize: 11),
              decoration: const InputDecoration(
                labelText: 'Client ID',
                hintText: '12345',
              ),
            ),
            const SizedBox(height: 7),
            TextField(
              controller: _secretCtrl,
              enabled: !connecting,
              obscureText: _obscureSecret,
              style: const TextStyle(fontSize: 11),
              decoration: InputDecoration(
                labelText: 'Client Secret',
                suffixIcon: IconButton(
                  iconSize: 15,
                  onPressed: () =>
                      setState(() => _obscureSecret = !_obscureSecret),
                  icon: Icon(
                    _obscureSecret
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                    color: DaTheme.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: connecting ? null : _submitManual,
              child: const Text('Bağlan'),
            ),
          ],
          if (widget.allowCancel) ...[
            const SizedBox(height: 6),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('İptal'),
            ),
          ],
        ],
      ),
    );
  }
}
