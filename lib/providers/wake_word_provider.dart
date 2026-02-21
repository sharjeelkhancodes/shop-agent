import 'package:flutter/material.dart';
import '../services/wake_word_service.dart';
import 'app_state_provider.dart';

class WakeWordProvider extends ChangeNotifier {
  final WakeWordService _wakeWordService;
  final AppStateProvider _appStateProvider;
  bool _isOverlayVisible = false;
  Function? _wakeWordCallback;

  WakeWordProvider(this._appStateProvider)
    : _wakeWordService = WakeWordService(
        onWakeWordDetected: () {
          // This will be replaced when setWakeWordCallback is called
        },
      );

  bool get isListening => _wakeWordService.isListening;
  bool get hasPermission => _wakeWordService.hasPermission;
  String get errorMessage => _wakeWordService.errorMessage;
  bool get isOverlayVisible => _isOverlayVisible;

  // Set the wake word callback
  void setWakeWordCallback(Function callback) {
    _wakeWordCallback = callback;

    // Reinitialize the service with our new callback
    reinitialize();
  }

  // Initialize with your access key from Picovoice Console
  Future<void> initialize(String accessKey) async {
    await _wakeWordService.initialize(accessKey);
  }

  // Start listening for wake word
  Future<void> startListening() async {
    await _wakeWordService.startListening();
  }

  // Stop listening for wake word
  Future<void> stopListening() async {
    await _wakeWordService.stopListening();
  }

  // Reinitialize the wake word service
  Future<void> reinitialize() async {
    // Create a new instance of the service with the updated callback
    if (_wakeWordCallback != null) {
      await _wakeWordService.reinitialize();
    }
  }

  // Show overlay when wake word is detected
  void showOverlay() {
    _isOverlayVisible = true;
    _appStateProvider.setOverlayShown(true);
    notifyListeners();
  }

  // Hide overlay
  void hideOverlay() {
    _isOverlayVisible = false;
    _appStateProvider.setOverlayShown(false);
    _appStateProvider.setWakeWordDetected(false);
    notifyListeners();
  }

  @override
  void dispose() {
    _wakeWordService.dispose();
    super.dispose();
  }
}
