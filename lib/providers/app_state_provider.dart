import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Colors;
import 'package:shopagent_app/widgets/bounding_box_overlay.dart';

class AppStateProvider extends ChangeNotifier {
  // Listening state - this indicates if the app is actively listening for wake words
  bool _isListening = false;
  bool get isListening => _isListening;

  void setListening(bool value) {
    _isListening = value;
    notifyListeners();
  }

  // Wake word detection state - this indicates if a wake word was just detected
  bool _wakeWordDetected = false;
  bool get wakeWordDetected => _wakeWordDetected;

  void setWakeWordDetected(bool value) {
    _wakeWordDetected = value;
    notifyListeners();
  }

  // Detection state
  List<BoundingBox>? _detectedObjects;
  List<BoundingBox>? get detectedObjects => _detectedObjects;

  void setDetectedObjects(List<BoundingBox>? objects) {
    _detectedObjects = objects;
    notifyListeners();
  }

  // Selected object
  BoundingBox? _selectedObject;
  BoundingBox? get selectedObject => _selectedObject;

  void selectObject(BoundingBox? object) {
    _selectedObject = object;
    notifyListeners();
  }

  // Search query
  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  // Captured image bytes to be sent to backend
  Uint8List? _capturedImageBytes;
  Uint8List? get capturedImageBytes => _capturedImageBytes;

  void setCapturedImageBytes(Uint8List? bytes) {
    _capturedImageBytes = bytes;
    notifyListeners();
  }

  // Mock data for testing
  void simulateObjectDetection() {
    // Simulate processing delay
    Future.delayed(const Duration(seconds: 2), () {
      // Mock detected objects
      setDetectedObjects([
        const BoundingBox(
          x: 0.2,
          y: 0.3,
          width: 0.4,
          height: 0.3,
          label: "Laptop",
          confidence: 0.95,
        ),
        const BoundingBox(
          x: 0.7,
          y: 0.1,
          width: 0.15,
          height: 0.25,
          label: "Phone",
          confidence: 0.88,
          color: Colors.green,
        ),
      ]);
    });
  }

  // Reset state
  void reset() {
    _isListening = false;
    _wakeWordDetected = false;
    _detectedObjects = null;
    _selectedObject = null;
    _searchQuery = '';
    _overlayShown = false;
    _transcribedText = '';
    _isTranscribing = false;
    _transcriptionComplete = false;
    _maskedImageBytes = null;
    _isSearchingProducts = false;
    _reverseResults = const [];
    notifyListeners();
  }

  // Overlay state - indicates if the overlay UI is currently shown
  bool _overlayShown = false;
  bool get overlayShown => _overlayShown;

  void setOverlayShown(bool value) {
    _overlayShown = value;
    notifyListeners();
  }

  // Speech recognition state
  String _transcribedText = '';
  String get transcribedText => _transcribedText;

  void setTranscribedText(String text) {
    _transcribedText = text;
    notifyListeners();
  }

  // Is currently transcribing
  bool _isTranscribing = false;
  bool get isTranscribing => _isTranscribing;

  void setTranscribing(bool value) {
    _isTranscribing = value;
    notifyListeners();
  }

  // Transcription complete
  bool _transcriptionComplete = false;
  bool get transcriptionComplete => _transcriptionComplete;

  void setTranscriptionComplete(bool value) {
    _transcriptionComplete = value;
    notifyListeners();
  }

  // Masked image (from visualization_complete)
  Uint8List? _maskedImageBytes;
  Uint8List? get maskedImageBytes => _maskedImageBytes;

  void setMaskedImageBytes(Uint8List? bytes) {
    _maskedImageBytes = bytes;
    notifyListeners();
  }

  // Reverse search loading and results
  bool _isSearchingProducts = false;
  bool get isSearchingProducts => _isSearchingProducts;

  void setIsSearchingProducts(bool value) {
    _isSearchingProducts = value;
    notifyListeners();
  }

  List<dynamic> _reverseResults = const [];
  List<dynamic> get reverseResults => _reverseResults;

  void setReverseResults(List<dynamic> results) {
    _reverseResults = results;
    notifyListeners();
  }
}
