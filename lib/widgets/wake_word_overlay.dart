import 'dart:math' as math;
import 'dart:ui';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shopagent_app/providers/app_state_provider.dart';
import 'package:shopagent_app/services/wake_word_service.dart';
import 'package:shopagent_app/widgets/results_popup.dart';
import 'package:shopagent_app/services/api_service.dart';
import 'package:shopagent_app/services/ws_service.dart';
import 'package:uuid/uuid.dart';
import 'dart:typed_data';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:flutter/services.dart';
import 'dart:io';

/// A full-screen overlay that simulates voice activation and listening
/// with animated visual feedback similar to Google Assistant or Siri.
class WakeWordOverlay extends StatefulWidget {
  /// Optional callback when the overlay is closed
  final VoidCallback? onClose;

  /// Whether to auto-dismiss after processing
  final bool autoDismiss;

  /// Duration before auto-dismissing
  final Duration autoDismissDuration;

  const WakeWordOverlay({
    super.key,
    this.onClose,
    this.autoDismiss = true,
    this.autoDismissDuration = const Duration(seconds: 5),
  });

  @override
  State<WakeWordOverlay> createState() => _WakeWordOverlayState();
}

enum ListeningPhase { listening, processing, completed }

class _WakeWordOverlayState extends State<WakeWordOverlay>
    with TickerProviderStateMixin {
  // Tracks the current phase of the voice interaction
  ListeningPhase _phase = ListeningPhase.listening;

  // Speech to text
  final SpeechToText _speechToText = SpeechToText();
  bool _speechEnabled = false;
  String _lastWords = '';

  // Animation controllers
  late AnimationController _fadeController;
  late AnimationController _waveformController;
  late Animation<double> _fadeAnimation;

  // Sound level for visualization (unused but kept for future UI)
  // double _soundLevel = 0.0;
  final List<double> _waveformHeights = List.generate(20, (_) => 0.3);
  // final math.Random _random = math.Random();

  // Timer for auto-stopping speech recognition
  bool _isListening = false;

  @override
  void initState() {
    super.initState();

    // Pause the wake word detection while overlay is active
    final wakeWordService = Provider.of<WakeWordService>(
      context,
      listen: false,
    );
    // Only stop if currently listening to avoid redundant calls
    if (wakeWordService.isListening) {
      wakeWordService.stopListening();
    }

    // Setup fade animation
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _fadeController.forward();

    // Setup waveform animation
    _waveformController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat();
    _waveformController.addListener(_updateWaveform);

    // Initialize speech recognition
    _initSpeech();
  }

  // Initialize speech recognition
  void _initSpeech() async {
    debugPrint('🎤 Initializing speech recognition');
    _speechEnabled = await _speechToText.initialize(
      onError: (error) {
        debugPrint('🎤 Speech recognition error: $error');
        _onSpeechError(error);
      },
      onStatus: (status) => debugPrint('🎤 Speech recognition status: $status'),
    );

    if (!mounted) {
      debugPrint('🎤 Widget unmounted after speech initialization');
      return;
    }

    if (_speechEnabled) {
      debugPrint('🎤 Speech recognition initialized successfully');
      _startListening();
    } else {
      debugPrint('Speech recognition not available');
      // Move to processing phase after a delay if speech recognition fails
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() {
            _phase = ListeningPhase.processing;
          });

          // Move to completed phase after processing
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) {
              setState(() {
                _phase = ListeningPhase.completed;
              });

              // Show results after completion
              Future.delayed(const Duration(milliseconds: 800), () {
                if (mounted) {
                  _showResults();
                }
              });
            }
          });
        }
      });
    }
  }

  // Update waveform animation
  void _updateWaveform() {
    if (!mounted) return;

    setState(() {
      for (int i = 0; i < _waveformHeights.length; i++) {
        switch (_phase) {
          case ListeningPhase.listening:
            // Default wave-like animation that doesn't depend on sound level
            final time = _waveformController.value * math.pi * 2;
            final offset = i / _waveformHeights.length * math.pi * 2;
            final sineValue = math.sin(time + offset) * 0.3;
            final secondaryWave = math.sin(time * 1.5 + offset * 0.8) * 0.15;
            _waveformHeights[i] = (0.4 + sineValue + secondaryWave).clamp(
              0.1,
              0.9,
            );
            break;

          case ListeningPhase.processing:
            // Scanning effect
            final scanPosition = (_waveformController.value * 2) % 2;
            final distance =
                (i / _waveformHeights.length -
                        (scanPosition > 1 ? 2 - scanPosition : scanPosition))
                    .abs();
            _waveformHeights[i] = (0.3 + math.max(0, 0.5 - distance * 5)).clamp(
              0.2,
              0.8,
            );
            break;

          case ListeningPhase.completed:
            // Synchronized grow-shrink
            final pulseValue =
                math.sin(_waveformController.value * math.pi * 2) * 0.3;
            _waveformHeights[i] = (0.4 + pulseValue).clamp(0.2, 0.7);
            break;
        }
      }
    });
  }

  // Start listening for speech
  void _startListening() async {
    final appState = Provider.of<AppStateProvider>(context, listen: false);

    // Reset the transcribed text
    appState.setTranscribedText('');
    appState.setTranscribing(true);

    // Stop any existing speech recognition session first
    if (_speechToText.isListening) {
      await _speechToText.stop();
    }

    debugPrint('🎤 Starting speech recognition');
    await _speechToText.listen(
      onResult: _onSpeechResult,
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: false,
        autoPunctuation: true,
      ),
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 5),
      onSoundLevelChange: (level) {},
    );

    if (mounted) {
      setState(() {
        _isListening = true;
      });
    }

    // Set a timer to stop listening after 30 seconds if not stopped already
    Future.delayed(const Duration(seconds: 30), () {
      if (_isListening && mounted) {
        _stopListening();
      }
    });

    debugPrint('🎤 Speech recognition started, listening active');
  }

  // Stop listening for speech
  void _stopListening() async {
    if (_isListening) {
      debugPrint('🎤 Stopping speech recognition');
      await _speechToText.stop();

      if (!mounted) {
        debugPrint('🎤 Widget unmounted after stopping speech recognition');
        return;
      }

      debugPrint('🎤 Speech recognition stopped, updating app state');
      final appState = Provider.of<AppStateProvider>(context, listen: false);
      appState.setTranscribing(false);
      appState.setTranscriptionComplete(true);

      setState(() {
        _isListening = false;
        _phase = ListeningPhase.processing;
      });
      debugPrint('🎤 Entered processing phase');

      // Trigger backend submission using the transcribed text
      final prompt = appState.transcribedText;
      await _submitToBackend(prompt);
    }
  }

  // Handle speech recognition results
  void _onSpeechResult(SpeechRecognitionResult result) {
    debugPrint('🎤 Speech result received: ${result.recognizedWords}');

    if (!mounted) {
      debugPrint('🎤 Widget unmounted, cannot process speech result');
      return;
    }

    final appState = Provider.of<AppStateProvider>(context, listen: false);
    setState(() {
      _lastWords = result.recognizedWords;
    });
    appState.setTranscribedText(_lastWords);

    debugPrint('🎤 Updated transcribed text: $_lastWords');

    // If this is a final result, move to processing phase
    if (result.finalResult) {
      debugPrint('🎤 Final result received, stopping listening');
      _stopListening();
    }
  }

  // Handle speech recognition errors
  void _onSpeechError(SpeechRecognitionError error) {
    debugPrint('🎤 Speech recognition error: $error');

    // If the error is "no match" (no speech detected), restart listening
    if (error.errorMsg == 'error_no_match' &&
        mounted &&
        _phase == ListeningPhase.listening) {
      debugPrint('🎤 No speech detected, restarting speech recognition');

      // Small delay before restarting
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted && _phase == ListeningPhase.listening) {
          _startListening();
        }
      });
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _waveformController.dispose();
    _speechToText.stop();

    debugPrint('🎭 OVERLAY DISPOSE - NOT restarting wake word service here');
    super.dispose();
  }

  // Show the results popup
  void _showResults() {
    debugPrint(
      '🎭 SHOW RESULTS - Setting overlayShown=false and closing overlay',
    );

    if (!mounted) {
      debugPrint('🎭 Widget unmounted, cannot show results');
      return;
    }

    final appState = Provider.of<AppStateProvider>(context, listen: false);
    appState.setOverlayShown(false);

    // Store the transcribed text as the search query
    if (appState.transcribedText.isNotEmpty) {
      appState.setSearchQuery(appState.transcribedText);
    }

    debugPrint('🎭 SHOW RESULTS - AppState.overlayShown set to false');

    // Make sure to call onClose before popping
    if (widget.onClose != null && mounted) {
      debugPrint('🎭 SHOW RESULTS - Calling onClose callback before popping');
      widget.onClose!();
    }

    Navigator.of(context).pop(); // Close the overlay
    debugPrint('🎭 SHOW RESULTS - Overlay popped from navigator');

    debugPrint('🎭 SHOW RESULTS - Opening results popup');
    // Show results popup as modal bottom sheet
    // By default show empty results if API not called yet
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ResultsPopup(products: const []),
    ).then((_) {
      debugPrint('🎭 SHOW RESULTS - Results popup closed');
      // We already called onClose before popping, so don't call it again here
    });
  }

  // Trigger backend integration once we have the transcript
  Future<void> _submitToBackend(String prompt) async {
    // Capture provider reference up-front so we can update it even after this
    // widget may have been closed/unmounted.
    final appStateRef = Provider.of<AppStateProvider>(context, listen: false);

    // Just-in-time load of latest screenshot bytes from native side
    Uint8List? imageBytes;
    try {
      const channel = MethodChannel('com.example.shopagent_app/wake_word');
      final String? path = await channel.invokeMethod<String>(
        'getLatestScreenshotPath',
      );
      if (path != null && path.isNotEmpty) {
        final file = File(path);
        if (await file.exists()) {
          imageBytes = await file.readAsBytes();
          appStateRef.setCapturedImageBytes(imageBytes);
          debugPrint('📸 Loaded screenshot bytes just before API request');
        }
      }
    } catch (e) {
      debugPrint('❌ Failed to load screenshot bytes before API: $e');
    }

    // Fallback to any bytes already present in provider
    imageBytes ??= appStateRef.capturedImageBytes;
    if (imageBytes == null) {
      debugPrint('⚠️ No captured image available; skipping backend submission');
      if (!mounted) return;
      // Ensure flags are reset and onClose is called to avoid loops
      appStateRef.setOverlayShown(false);
      appStateRef.setWakeWordDetected(false);
      if (widget.onClose != null) {
        widget.onClose!();
      }
      // Fallback: close overlay (if still mounted) and show empty results
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => ResultsPopup(products: const []),
      );
      return;
    }

    final requestId = const Uuid().v4();
    final api = ApiService();
    final ws = WsService();

    // Connect websocket for progress/detections
    ws.connect(
      requestId: requestId,
      onEvent: (event) async {
        debugPrint('🔌 WS event: ${event.type}');
        if (event.type == 'visualization_complete') {
          // Decode masked image and show results popup with loader
          final masked = event.data['masked_image_base64'];
          if (masked is String && masked.isNotEmpty) {
            try {
              final String b64 = masked.startsWith('data:')
                  ? masked.substring(masked.indexOf(',') + 1)
                  : masked;
              final bytes = base64Decode(b64);
              appStateRef.setMaskedImageBytes(bytes);
              appStateRef.setIsSearchingProducts(true);

              // Close overlay and open results popup (loader shown inside)
              if (mounted) {
                _showResults();
              }
            } catch (e) {
              debugPrint('❌ Failed to decode masked image: $e');
            }
          }
        }
      },
      onError: (e) => debugPrint('🔌 WS error: $e'),
      onDone: () => debugPrint('🔌 WS closed'),
    );

    try {
      final response = await api.submitSearch(
        imageBytes: imageBytes,
        prompt: prompt,
        requestId: requestId,
      );
      // Update provider with reverse results and stop loading; popup will update
      appStateRef.setReverseResults(response.reverseResults);
      appStateRef.setIsSearchingProducts(false);
      // Optionally reset flags to avoid loops
      appStateRef.setOverlayShown(false);
      appStateRef.setWakeWordDetected(false);
      if (mounted && widget.onClose != null) {
        widget.onClose!();
      }
    } catch (e) {
      debugPrint('❌ API submission failed: $e');
      appStateRef.setIsSearchingProducts(false);
    } finally {
      ws.close();
    }
  }

  // Close the overlay with a fade-out animation
  void _closeOverlay() {
    debugPrint('🎭 CLOSE OVERLAY - User clicked close button');

    if (!mounted) {
      debugPrint('🎭 Widget unmounted, cannot close overlay');
      return;
    }

    final appState = Provider.of<AppStateProvider>(context, listen: false);
    appState.setOverlayShown(false);

    // Stop speech recognition if active
    if (_isListening) {
      _speechToText.stop();
    }

    _fadeController.reverse().then((_) {
      debugPrint(
        '🎭 CLOSE OVERLAY - Fade out complete, calling onClose and popping',
      );
      if (widget.onClose != null) {
        widget.onClose!();
      }
      Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppStateProvider>(context);
    final transcribedText = appState.transcribedText;

    return AnimatedBuilder(
      animation: _fadeAnimation,
      builder: (context, child) {
        return Opacity(
          opacity: _fadeAnimation.value,
          child: Material(
            type: MaterialType.transparency,
            child: Stack(
              children: [
                // Blurred background
                Positioned.fill(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(color: Colors.black.withAlpha(102)),
                  ),
                ),

                // Main content container with glass effect
                Positioned.fill(
                  child: SafeArea(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Glass card with liquid effect
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              width: double.infinity,
                              constraints: const BoxConstraints(maxWidth: 400),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: _getGradientColors(),
                                ),
                                borderRadius: BorderRadius.circular(32),
                                border: Border.all(
                                  color: Colors.white.withAlpha(51),
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: _getPhaseColor().withAlpha(51),
                                    blurRadius: 20,
                                    spreadRadius: 5,
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(32),
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(
                                    sigmaX: 20,
                                    sigmaY: 20,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(32.0),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        // State icon
                                        AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 300,
                                          ),
                                          width: 80,
                                          height: 80,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: LinearGradient(
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                              colors: [
                                                _getPhaseColor().withAlpha(77),
                                                _getPhaseColor().withAlpha(26),
                                              ],
                                            ),
                                            border: Border.all(
                                              color: Colors.white.withAlpha(
                                                128,
                                              ),
                                              width: 1.5,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: _getPhaseColor()
                                                    .withAlpha(128),
                                                blurRadius: 20,
                                                spreadRadius: 5,
                                              ),
                                            ],
                                          ),
                                          child: _buildPhaseIcon(),
                                        ),

                                        const SizedBox(height: 24),

                                        // Waveform visualization
                                        SizedBox(
                                          height: 64,
                                          width: 256,
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: List.generate(
                                              _waveformHeights.length,
                                              (index) =>
                                                  _buildWaveformBar(index),
                                            ),
                                          ),
                                        ),

                                        const SizedBox(height: 32),

                                        // Phase text
                                        AnimatedDefaultTextStyle(
                                          duration: const Duration(
                                            milliseconds: 300,
                                          ),
                                          style: TextStyle(
                                            color: _getTextColor(),
                                            fontSize: 24,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          child: Text(_getPhaseText()),
                                        ),

                                        const SizedBox(height: 16),

                                        // Transcribed text area
                                        Container(
                                          width: double.infinity,
                                          constraints: const BoxConstraints(
                                            minHeight: 80,
                                            maxHeight: 160,
                                          ),
                                          padding: const EdgeInsets.all(16),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withAlpha(26),
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                          ),
                                          child: SingleChildScrollView(
                                            child: AnimatedDefaultTextStyle(
                                              duration: const Duration(
                                                milliseconds: 300,
                                              ),
                                              style: TextStyle(
                                                color: transcribedText.isEmpty
                                                    ? _getTextColor()
                                                          .withOpacity(0.7)
                                                    : _getTextColor(),
                                                fontSize: 18,
                                                height: 1.5,
                                              ),
                                              child: Text(
                                                transcribedText.isEmpty
                                                    ? _getPhaseSubtitle()
                                                    : transcribedText,
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                          ),
                                        ),

                                        const SizedBox(height: 24),

                                        // Progress indicator (only in processing phase)
                                        if (_phase == ListeningPhase.processing)
                                          LinearProgressIndicator(
                                            backgroundColor: Colors.white
                                                .withAlpha(26),
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  _getPhaseColor(),
                                                ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Close button
                Positioned(
                  top: 40,
                  right: 20,
                  child: TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 300),
                    tween: Tween<double>(begin: 0.8, end: 1.0),
                    builder: (context, value, child) {
                      return Transform.scale(
                        scale: value,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.black.withAlpha(77),
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: const Icon(
                              Icons.close,
                              color: Colors.white,
                              size: 24,
                            ),
                            onPressed: _closeOverlay,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Build a single waveform bar
  Widget _buildWaveformBar(int index) {
    final height = _waveformHeights[index] * 100;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 75),
        height: height,
        width: 8,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              _getPhaseColor().withOpacity(0.8),
              _getPhaseColor().withOpacity(0.6),
            ],
          ),
        ),
      ),
    );
  }

  // Build the phase icon with appropriate animation
  Widget _buildPhaseIcon() {
    switch (_phase) {
      case ListeningPhase.listening:
        return Icon(Icons.mic, color: _getTextColor(), size: 36);
      case ListeningPhase.processing:
        return RotationTransition(
          turns: _waveformController,
          child: Icon(Icons.autorenew, color: _getTextColor(), size: 36),
        );
      case ListeningPhase.completed:
        return Icon(Icons.check_circle, color: _getTextColor(), size: 36);
    }
  }

  // Helper methods for phase-specific UI elements
  String _getPhaseText() {
    switch (_phase) {
      case ListeningPhase.listening:
        return 'Listening...';
      case ListeningPhase.processing:
        return 'Processing...';
      case ListeningPhase.completed:
        return 'Got it!';
    }
  }

  String _getPhaseSubtitle() {
    switch (_phase) {
      case ListeningPhase.listening:
        return 'Speak now';
      case ListeningPhase.processing:
        return 'Just a moment';
      case ListeningPhase.completed:
        return 'Finding products for you';
    }
  }

  Color _getPhaseColor() {
    switch (_phase) {
      case ListeningPhase.listening:
        return Colors.blue;
      case ListeningPhase.processing:
        return Colors.amber;
      case ListeningPhase.completed:
        return Colors.green;
    }
  }

  Color _getTextColor() {
    switch (_phase) {
      case ListeningPhase.listening:
        return Colors.blue.shade100;
      case ListeningPhase.processing:
        return Colors.amber.shade100;
      case ListeningPhase.completed:
        return Colors.green.shade100;
    }
  }

  List<Color> _getGradientColors() {
    switch (_phase) {
      case ListeningPhase.listening:
        return [
          Colors.blue.shade500.withAlpha(51),
          Colors.purple.shade500.withAlpha(51),
          Colors.cyan.shade500.withAlpha(51),
        ];
      case ListeningPhase.processing:
        return [
          Colors.amber.shade500.withAlpha(51),
          Colors.orange.shade500.withAlpha(51),
          Colors.yellow.shade500.withAlpha(51),
        ];
      case ListeningPhase.completed:
        return [
          Colors.green.shade500.withAlpha(51),
          Colors.teal.shade500.withAlpha(51),
          Colors.lightGreen.shade500.withAlpha(51),
        ];
    }
  }
}
