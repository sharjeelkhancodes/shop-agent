import 'package:flutter/material.dart';
import 'package:bg_launcher/bg_launcher.dart';

/// A service to handle bringing the app to the foreground when the wake word is detected
class ForegroundLauncher {
  /// Bring the app to the foreground using the bg_launcher package
  static Future<void> bringAppToForeground() async {
    try {
      debugPrint('🔄 Bringing app to foreground using bg_launcher');

       BgLauncher.bringAppToForeground(
        action: 'com.example.shopagent_app.WAKE_WORD_DETECTED',
        extras: {
          "title": "ShopAgent Activated",
          "message": "Wake word detected",
          "priority": "high",
          "visibility": "public",
          "notificationId": "1",
        },
      );

      debugPrint('🔄 App brought to foreground successfully');
    } catch (e) {
      debugPrint('🔄 Error bringing app to foreground: $e');
    }
  }

  /// Launch the foreground action without waiting for it to complete
  static void launchForegroundAction() {
    // Start the operation without awaiting its completion
    bringAppToForeground()
        .then((_) {
          // Operation completed
          debugPrint('🔄 Foreground launch operation completed');
        })
        .catchError((error) {
          // Handle any errors
          debugPrint('🔄 Error in foreground launch: $error');
        });
  }
}
