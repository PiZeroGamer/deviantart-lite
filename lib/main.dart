import 'dart:async';
import 'package:flutter/material.dart';
import 'state/app_controller.dart';
import 'theme/app_theme.dart';
import 'ui/wear_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Keep decoded image cache tight for Wear OS RAM/battery efficiency.
  PaintingBinding.instance.imageCache.maximumSize = 30;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 10 * 1024 * 1024;

  final controller = AppController();
  runApp(DeviantArtLiteApp(controller: controller));
  unawaited(controller.init());
}

class DeviantArtLiteApp extends StatelessWidget {
  final AppController controller;

  const DeviantArtLiteApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DA Lite',
      debugShowCheckedModeBanner: false,
      theme: DaTheme.amoled(),
      home: WearShell(controller: controller),
    );
  }
}
