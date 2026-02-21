import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class OverlayPermissionService {
  static const platform = MethodChannel('com.example.shopagent_app/wake_word');

  /// Check if the app has overlay permission
  static Future<bool> checkOverlayPermission() async {
    try {
      final bool hasPermission = await platform.invokeMethod('checkOverlayPermission');
      debugPrint('🔄 Overlay permission check: $hasPermission');
      return hasPermission;
    } on PlatformException catch (e) {
      debugPrint('🔄 Error checking overlay permission: ${e.message}');
      return false;
    }
  }

  /// Request overlay permission
  static Future<void> requestOverlayPermission() async {
    try {
      await platform.invokeMethod('requestOverlayPermission');
      debugPrint('🔄 Overlay permission requested');
    } on PlatformException catch (e) {
      debugPrint('🔄 Error requesting overlay permission: ${e.message}');
    }
  }

  /// Ensure the app has overlay permission, requesting if needed
  static Future<bool> ensureOverlayPermission() async {
    bool hasPermission = await checkOverlayPermission();
    
    if (!hasPermission) {
      await requestOverlayPermission();
      // Check again after request
      hasPermission = await checkOverlayPermission();
    }
    
    return hasPermission;
  }
} 