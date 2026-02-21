import 'package:flutter/material.dart';
import 'dart:io';
import 'package:shopagent_app/services/background_wake_word_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppLifecycleObserver extends WidgetsBindingObserver {
  final BuildContext context;
  final Function onWakeWordDetected;

  AppLifecycleObserver(this.context, this.onWakeWordDetected) {
    // Set up the method call handler
    if (Platform.isAndroid) {
      BackgroundWakeWordService.setupMethodCallHandler(() {
        onWakeWordDetected();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (Platform.isAndroid) {
      if (state == AppLifecycleState.paused) {
        // App going to background
        debugPrint('🔄 App going to background - starting background service');
        final accessKey = dotenv.env['PICOVOICE_ACCESS_KEY'] ?? '';
        BackgroundWakeWordService.startBackgroundService(accessKey);
      } else if (state == AppLifecycleState.resumed) {
        // App coming to foreground
        debugPrint('🔄 App coming to foreground - stopping background service');
        BackgroundWakeWordService.stopBackgroundService();
      }
    }
  }
}
