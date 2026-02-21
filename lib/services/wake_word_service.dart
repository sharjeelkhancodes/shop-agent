import 'dart:async';
import 'package:flutter/material.dart';
import 'package:porcupine_flutter/porcupine_error.dart';
import 'package:porcupine_flutter/porcupine_manager.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shopagent_app/services/background_wake_word_service.dart';
import 'package:flutter/services.dart';
import 'dart:io';

class WakeWordService extends ChangeNotifier {
  PorcupineManager? _porcupineManager;
  bool _isListening = false;
  bool _hasPermission = false;
  String _errorMessage = '';
  DateTime? _lastDetectionAt;

  // Callback function for when wake word is detected
  Function? _onWakeWordDetected;

  // Getter and setter for the callback
  Function? get onWakeWordDetected => _onWakeWordDetected;
  set onWakeWordDetected(Function? callback) {
    _onWakeWordDetected = callback;
  }

  bool get isListening => _isListening;
  bool get hasPermission => _hasPermission;
  String get errorMessage => _errorMessage;

  WakeWordService({Function? onWakeWordDetected}) {
    _onWakeWordDetected = onWakeWordDetected;
  }

  // Initialize the wake word detection
  Future<void> initialize(String accessKey) async {
    try {
      // Check and request microphone permission
      await _checkPermissions();

      if (!_hasPermission) {
        _errorMessage =
            'Microphone permission is required for wake word detection';
        notifyListeners();
        return;
      }

      // Define the path to the keyword file
      String keywordAsset = "assets/models/hey_shopagent.ppn";

      debugPrint(
        'Attempting to load wake word model from: assets/models/hey_shopagent.ppn',
      );

      // Create the wake word detector with your custom model
      _porcupineManager = await PorcupineManager.fromKeywordPaths(
        accessKey,
        [keywordAsset],
        _wakeWordCallback,
        sensitivities: [0.9],
      );

      _errorMessage = '';
      notifyListeners();
    } on PorcupineException catch (error) {
      _errorMessage =
          'Failed to initialize wake word service: ${error.message}';
      notifyListeners();
    }
  }

  // Start listening for the wake word
  Future<void> startListening() async {
    debugPrint(
      '▶️ START LISTENING called - current state: isListening=$_isListening',
    );

    if (_porcupineManager != null && !_isListening) {
      try {
        await _porcupineManager!.start();
        _isListening = true;
        debugPrint('▶️ Listening started successfully');
        notifyListeners();
      } catch (error) {
        _errorMessage = 'Failed to start listening: $error';
        debugPrint('Error starting wake word detection: $error');
        notifyListeners();
      }
    } else {
      debugPrint(
        'Cannot start listening: porcupineManager=${_porcupineManager != null}, isListening=$_isListening',
      );
    }
  }

  // Stop listening for the wake word
  Future<void> stopListening() async {
    debugPrint(
      '⏹️ STOP LISTENING called - current state: isListening=$_isListening',
    );

    if (_porcupineManager != null && _isListening) {
      try {
        await _porcupineManager!.stop();
        _isListening = false;
        debugPrint('⏹️ Listening stopped successfully');
        notifyListeners();
      } catch (error) {
        _errorMessage = 'Failed to stop listening: $error';
        notifyListeners();
      }
    }
  }

  // Release resources when no longer needed
  @override
  Future<void> dispose() async {
    if (_porcupineManager != null) {
      await _porcupineManager!.delete();
      _porcupineManager = null;
    }
    super.dispose();
  }

  // Check for microphone permissions
  Future<void> _checkPermissions() async {
    final status = await Permission.microphone.status;

    if (status.isDenied) {
      final result = await Permission.microphone.request();
      _hasPermission = result.isGranted;
    } else {
      _hasPermission = status.isGranted;
    }

    notifyListeners();
  }

  // Callback function when wake word is detected
  void _wakeWordCallback(int keywordIndex) async {
    debugPrint('🎤 WAKE WORD DETECTED! - keywordIndex: $keywordIndex');

    // Debounce to prevent rapid re-entry causing loops
    final now = DateTime.now();
    if (_lastDetectionAt != null &&
        now.difference(_lastDetectionAt!) < const Duration(seconds: 2)) {
      debugPrint('⏱️ Ignoring duplicate detection within debounce window');
      return;
    }
    _lastDetectionAt = now;

    if (_onWakeWordDetected != null) {
      // Stop listening immediately to prevent multiple detections
      stopListening();
      debugPrint('🎤 Stopped listening after wake word detection');

      // Call the callback
      debugPrint('🎤 Calling onWakeWordDetected callback');
      _onWakeWordDetected!();

      // Try to bring app to foreground if needed
      try {
        debugPrint('🎤 Calling native method for screenshot capture');
        await BackgroundWakeWordService.platform.invokeMethod(
          'wakeWordDetected',
        );
        debugPrint('🎤 Screenshot capture requested');

        // Retrieve latest screenshot path from native and load bytes
        const channel = MethodChannel('com.example.shopagent_app/wake_word');
        final String? path = await channel.invokeMethod<String>(
          'getLatestScreenshotPath',
        );
        if (path != null && path.isNotEmpty) {
          final file = File(path);
          if (await file.exists()) {
            final bytes = await file.readAsBytes();
            // We need a context to access AppStateProvider; since this is a service class,
            // the widget that handles overlay should set captured bytes after activation.
            // For now, log that bytes are available.
            debugPrint('📸 Screenshot bytes loaded: ${bytes.length} bytes');
          } else {
            debugPrint('📸 Screenshot file not found at $path');
          }
        }

        // Bring app to foreground after screenshot is captured
        BackgroundWakeWordService.bringAppToForeground();
      } catch (e) {
        debugPrint('🎤 Error in wake word callback: $e');
      }
    }
  }

  // Reinitialize the wake word service
  Future<void> reinitialize() async {
    debugPrint('🔄 REINITIALIZING wake word service...');

    // First clean up existing resources
    if (_porcupineManager != null) {
      try {
        if (_isListening) {
          debugPrint('🔄 REINIT - Stopping current listening session');
          await _porcupineManager!.stop();
        }
        debugPrint('🔄 REINIT - Deleting porcupine manager');
        await _porcupineManager!.delete();
        _porcupineManager = null;
      } catch (e) {
        debugPrint('🔄 REINIT - Error cleaning up wake word service: $e');
      }
    }

    _isListening = false;
    debugPrint('🔄 REINIT - Reset isListening to false');

    // Get access key
    final accessKey = dotenv.env['PICOVOICE_ACCESS_KEY'] ?? '';
    debugPrint('🔄 REINIT - Retrieved access key from env');

    // Reinitialize with fresh instance
    try {
      debugPrint('🔄 REINIT - Checking microphone permissions');
      await _checkPermissions();

      String keywordAsset = "assets/models/hey_shopagent.ppn";
      debugPrint(
        '🔄 REINIT - Attempting to load wake word model from: $keywordAsset',
      );

      _porcupineManager = await PorcupineManager.fromKeywordPaths(
        accessKey,
        [keywordAsset],
        _wakeWordCallback,
        sensitivities: [0.9],
      );
      debugPrint('🔄 REINIT - Created new porcupine manager instance');

      // Start listening immediately
      debugPrint('🔄 REINIT - Starting listening session');
      await _porcupineManager!.start();
      _isListening = true;
      _errorMessage = '';

      debugPrint(
        '🔄 Wake word service reinitialized - isListening: $_isListening',
      );
      notifyListeners();
    } catch (error) {
      _errorMessage = 'Failed to reinitialize wake word service: $error';
      debugPrint('🔄 REINIT ERROR - $_errorMessage');
      notifyListeners();
    }
  }
}
