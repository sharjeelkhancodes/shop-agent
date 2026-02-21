import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shopagent_app/providers/app_state_provider.dart';
import 'package:shopagent_app/services/wake_word_service.dart';
import 'package:shopagent_app/themes/app_theme.dart';
import 'package:shopagent_app/widgets/wake_word_overlay.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _wakeWordInitialized = false;
  bool _isShowingOverlay = false;

  @override
  void initState() {
    super.initState();

    // Setup pulse animation for the microphone
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Make the animation repeat
    _pulseController.repeat(reverse: true);

    // Initialize wake word detection after the first frame is rendered
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeWakeWordDetection();
    });
  }

  // Initialize the wake word detection service
  Future<void> _initializeWakeWordDetection() async {
    if (_wakeWordInitialized) return;

    final wakeWordService = Provider.of<WakeWordService>(
      context,
      listen: false,
    );

    // Get the access key from .env file
    final accessKey = dotenv.env['PICOVOICE_ACCESS_KEY'] ?? '';
    await wakeWordService.initialize(accessKey);
    await wakeWordService.startListening();

    setState(() {
      _wakeWordInitialized = true;
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    // Stop the wake word service when the screen is disposed
    final wakeWordService = Provider.of<WakeWordService>(
      context,
      listen: false,
    );
    wakeWordService.stopListening();
    super.dispose();
  }

  // Show the wake word overlay dialog
  void _showWakeWordOverlay() {
    debugPrint(
      '🏠 SHOW OVERLAY - Called with isShowingOverlay=$_isShowingOverlay',
    );

    // Check if overlay is already showing
    if (_isShowingOverlay) {
      debugPrint('🏠 SHOW OVERLAY - Prevented duplicate overlay');
      return;
    }

    // Set flag to prevent re-entry
    setState(() {
      _isShowingOverlay = true;
    });
    debugPrint('🏠 SHOW OVERLAY - Set isShowingOverlay=true');

    final wakeWordService = Provider.of<WakeWordService>(
      context,
      listen: false,
    );
    debugPrint('🏠 SHOW OVERLAY - Stopping wake word service');
    wakeWordService.stopListening();

    final appState = Provider.of<AppStateProvider>(context, listen: false);
    appState.setOverlayShown(true);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => WakeWordOverlay(
        onClose: () {
          debugPrint('🏠 OVERLAY CLOSED - onClose callback triggered');

          // Reset all state flags
          appState.setOverlayShown(false);
          appState.setWakeWordDetected(false);
          debugPrint('🏠 OVERLAY CLOSED - Reset app state flags');

          setState(() {
            _isShowingOverlay = false;
            debugPrint('🏠 OVERLAY CLOSED - Reset isShowingOverlay=false');
          });

          // Add delay before reinitializing wake word detection
          debugPrint(
            '🏠 OVERLAY CLOSED - Scheduling wake word reinitialization',
          );
          Future.delayed(const Duration(milliseconds: 1000), () {
            debugPrint(
              '🏠 OVERLAY CLOSED - Reinitializing wake word service after delay',
            );
            wakeWordService.reinitialize();
          });
        },
      ),
    ).then((_) {
      debugPrint('🏠 DIALOG DISMISSED - Dialog then() callback triggered');
      // Double-check that isShowingOverlay is reset
      if (_isShowingOverlay) {
        debugPrint(
          '🏠 DIALOG DISMISSED - isShowingOverlay still true, resetting',
        );
        setState(() {
          _isShowingOverlay = false;
        });
      }
    });
  }

  // Add this method to your HomeScreen class
  void _navigateToBoundingBoxDemo() {
    context.go('/bounding-box-demo');
  }

  // Handle wake word detection
  void _handleWakeWordDetected() {
    debugPrint('🏠 WAKE WORD DETECTED - Handling wake word detection');

    final appState = Provider.of<AppStateProvider>(context, listen: false);
    appState.setWakeWordDetected(true);

    // Show the overlay
    _showWakeWordOverlay();
  }

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppStateProvider>(context);
    final wakeWordService = Provider.of<WakeWordService>(context);
    final theme = Theme.of(context);

    debugPrint(
      '🏠 HOME BUILD - States: wakeWordDetected=${appState.wakeWordDetected}, '
      'overlayShown=${appState.overlayShown}, '
      'isShowingOverlay=$_isShowingOverlay, '
      'wakeWordActive=${wakeWordService.isListening}',
    );

    // Show wake word overlay if wake word is detected and we're not already showing it
    if (appState.wakeWordDetected &&
        !appState.overlayShown &&
        !_isShowingOverlay) {
      debugPrint('🏠 SHOWING OVERLAY - Condition met to show overlay');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        debugPrint(
          '🏠 POST FRAME - Showing overlay due to wake word detection',
        );
        _showWakeWordOverlay();
      });
    }

    return Scaffold(
      body: Stack(
        children: [
          // Background with gradient
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppTheme.backgroundLight, Colors.white],
              ),
            ),
          ),

          // Main content
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  children: [
                    // App bar area with logo placeholder
                    const SizedBox(height: 40),
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withAlpha(26),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.primaryColor.withAlpha(51),
                            blurRadius: 10,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Text(
                          "SA",
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      "ShopAgent",
                      style: theme.textTheme.displayMedium?.copyWith(
                        color: AppTheme.primaryColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    // Expanded area with main content
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Welcome message
                          Text(
                            "Your AI Shopping Assistant",
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: AppTheme.textDark.withAlpha(179),
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 40),

                          // Microphone animation
                          InkWell(
                            onTap: () {
                              // Simulate wake word detection
                              _handleWakeWordDetected();
                            },
                            customBorder: const CircleBorder(),
                            child: AnimatedBuilder(
                              animation: _pulseAnimation,
                              builder: (context, child) {
                                return Transform.scale(
                                  scale: _pulseAnimation.value,
                                  child: Container(
                                    width: 120,
                                    height: 120,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          AppTheme.primaryColor,
                                          AppTheme.secondaryColor,
                                        ],
                                      ),
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppTheme.primaryColor
                                              .withAlpha(77),
                                          blurRadius: 20,
                                          spreadRadius: 5,
                                        ),
                                      ],
                                    ),
                                    child: const Icon(
                                      Icons.mic,
                                      color: Colors.white,
                                      size: 48,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),

                          const SizedBox(height: 40),
                          Text(
                            'Say "Hey ShopAgent" to begin',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                            textAlign: TextAlign.center,
                          ),

                          // Show wake word service status
                          if (!_wakeWordInitialized)
                            Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: Text(
                                'Initializing wake word detection...',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: Colors.grey,
                                ),
                              ),
                            )
                          else if (wakeWordService.errorMessage.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: Text(
                                'Error: ${wakeWordService.errorMessage}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: Colors.red,
                                ),
                              ),
                            )
                          else if (wakeWordService.isListening)
                            Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.green,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Wake word detection active',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: Colors.green,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),

                    // Bottom area with buttons
                    Padding(
                      padding: const EdgeInsets.only(bottom: 40),
                      child: Column(
                        children: [
                          ElevatedButton(
                            onPressed: _handleWakeWordDetected,
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(200, 50),
                            ),
                            child: const Text('Simulate Wake Word'),
                          ),
                          const SizedBox(height: 16),
                          // Add this button somewhere in your UI
                          ElevatedButton(
                            onPressed: _navigateToBoundingBoxDemo,
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(200, 50),
                            ),
                            child: const Text('Object Detection Demo'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
