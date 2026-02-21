import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:porcupine_flutter/porcupine_manager.dart';
import 'package:porcupine_flutter/porcupine.dart';
import 'package:flutter_voice_processor/flutter_voice_processor.dart';
import 'dart:isolate';
import 'package:bg_launcher/bg_launcher.dart';

class BackgroundWakeWordService {
  static const platform = MethodChannel('com.example.shopagent_app/wake_word');
  static PorcupineManager? _porcupineManager;
  static bool _isRunning = false;
  static Function? _onWakeWordDetected;

  // Set the wake word detection callback
  static void setWakeWordCallback(Function callback) {
    _onWakeWordDetected = callback;
    debugPrint('🔄 BACKGROUND - Wake word callback set');
  }

  // Method to start the background service
  static Future<void> startBackgroundService(String accessKey) async {
    try {
      await platform.invokeMethod('startBackgroundService', {
        'accessKey': accessKey,
      });
      debugPrint('🔄 Background service start requested');
    } on PlatformException catch (e) {
      debugPrint('Error starting background service: ${e.message}');
    }
  }

  // Method to stop the background service
  static Future<void> stopBackgroundService() async {
    try {
      await platform.invokeMethod('stopBackgroundService');
      debugPrint('🔄 Background service stop requested');
    } on PlatformException catch (e) {
      debugPrint('Error stopping background service: ${e.message}');
    }
  }

  // Set up method call handler for wake word detection
  static void setupMethodCallHandler(Function onWakeWordDetected) {
    _onWakeWordDetected = onWakeWordDetected;

    platform.setMethodCallHandler((call) async {
      if (call.method == 'onWakeWordDetected') {
        debugPrint('🎤 Wake word detected in background!');

        // Bring app to foreground when wake word is detected
        bringAppToForeground();

        // Then call the callback if set
        if (_onWakeWordDetected != null) {
          _onWakeWordDetected!();
        }
      }

      return null;
    });

    debugPrint('🔄 BACKGROUND - Method call handler set up');
  }

  // Method to bring the app to foreground using bg_launcher
  static void bringAppToForeground() async {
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
      debugPrint('🔄 Error in bringAppToForeground: $e');
    }
  }

  // Method to initialize Porcupine in the background isolate
  static Future<void> initializeBackgroundDetection() async {
    if (_isRunning) return;

    try {
      // Wait for method call from native side with access key
      platform.setMethodCallHandler((call) async {
        if (call.method == 'startWakeWordDetection') {
          final accessKey = call.arguments['accessKey'] as String;
          await _initializePorcupine(accessKey);
        } else if (call.method == 'stopWakeWordDetection') {
          await dispose();
        } else if (call.method == 'onWakeWordDetected') {
          debugPrint('🎤 Wake word detected in background isolate!');

          // Bring app to foreground when wake word is detected
          bringAppToForeground();

          // Call the callback if set
          if (_onWakeWordDetected != null) {
            _onWakeWordDetected!();
          }
        } else if (call.method == 'forceStopProcessing') {
          // Force stop all processing immediately
          _isRunning = false;
          debugPrint('🔄 BACKGROUND - Forced stop of all processing');

          // Stop and release all resources
          await dispose();

          // Explicitly stop the voice processor
          try {
            await VoiceProcessor.instance?.stop();
            debugPrint('🔄 BACKGROUND - Voice processor explicitly stopped');
          } catch (e) {
            debugPrint('🔄 BACKGROUND - Error stopping voice processor: $e');
          }

          // Force exit the background isolate
          try {
            debugPrint('🔄 BACKGROUND - Forcing exit of background isolate');
            Isolate.current.kill(priority: Isolate.immediate);
          } catch (e) {
            debugPrint('🔄 BACKGROUND - Error killing isolate: $e');
          }
        }

        return null;
      });

      debugPrint('🔄 BACKGROUND - Waiting for start command with access key');
    } catch (error) {
      debugPrint('🔄 BACKGROUND ERROR - Failed to initialize: $error');
    }
  }

  // Helper method to initialize Porcupine with the provided access key
  static Future<void> _initializePorcupine(String accessKey) async {
    try {
      debugPrint(
        '🔄 BACKGROUND - Initializing Porcupine with provided access key',
      );

      // Use the hard-coded path that we know works in the background
      String keywordPath =
          "/data/user/0/com.example.shopagent_app/app_flutter/assets/models/hey_shopagent.ppn";

      try {
        // Create and store Porcupine instance
        final porcupine = await Porcupine.fromKeywordPaths(
          accessKey,
          [keywordPath],
          sensitivities: [0.9],
        );

        // Store the instance in a static variable if needed
        // _porcupineInstance = porcupine;

        debugPrint('🔄 BACKGROUND - Porcupine initialized successfully');
        debugPrint(
          '🔄 BACKGROUND - Frame length: ${porcupine.frameLength}, Sample rate: ${porcupine.sampleRate}',
        );

        _isRunning = true;
        debugPrint('🔄 BACKGROUND - Ready to process audio');
      } catch (e) {
        debugPrint('🔄 BACKGROUND ERROR - Failed to initialize Porcupine: $e');
      }
    } catch (error) {
      debugPrint('🔄 BACKGROUND ERROR - Failed to initialize: $error');
    }
  }

  // Clean up resources
  static Future<void> dispose() async {
    if (_porcupineManager != null) {
      await _porcupineManager!.stop();
      await _porcupineManager!.delete();
      _porcupineManager = null;
      _isRunning = false;
    }
  }
}
