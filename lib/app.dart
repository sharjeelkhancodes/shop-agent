import 'package:flutter/material.dart';
import 'package:shopagent_app/routes/app_routes.dart';
import 'package:shopagent_app/themes/app_theme.dart';
import 'package:shopagent_app/services/app_lifecycle_observer.dart';
import 'package:provider/provider.dart';
import 'package:shopagent_app/providers/app_state_provider.dart';
import 'package:shopagent_app/providers/wake_word_provider.dart';
import 'package:shopagent_app/services/overlay_permission_service.dart';
import 'package:shopagent_app/services/wake_word_service.dart';

class ShopAgentApp extends StatefulWidget {
  const ShopAgentApp({super.key});

  @override
  State<ShopAgentApp> createState() => _ShopAgentAppState();
}

class _ShopAgentAppState extends State<ShopAgentApp> {
  late AppLifecycleObserver _lifecycleObserver;
  final AppStateProvider _appStateProvider = AppStateProvider();

  @override
  void initState() {
    super.initState();

    // Initialize the lifecycle observer
    _lifecycleObserver = AppLifecycleObserver(context, _onWakeWordDetected);

    // Register the observer
    WidgetsBinding.instance.addObserver(_lifecycleObserver);

    // Request overlay permission after first frame is rendered
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _requestOverlayPermission();
    });
  }

  // Request overlay permission needed for bg_launcher
  Future<void> _requestOverlayPermission() async {
    final hasPermission =
        await OverlayPermissionService.ensureOverlayPermission();
    debugPrint('🔄 Overlay permission status: $hasPermission');
  }

  // Handle wake word detection from background
  void _onWakeWordDetected() {
    debugPrint('🎤 Wake word detected from background!');
    (() async {
      try {
        // Intentionally defer loading screenshot bytes until just before the API request
      } catch (e) {
        debugPrint('Failed to load screenshot bytes in app: $e');
      }
      // Trigger overlay
      _appStateProvider.setWakeWordDetected(true);
    })();
  }

  @override
  void dispose() {
    // Unregister the observer
    WidgetsBinding.instance.removeObserver(_lifecycleObserver);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // App state provider
        ChangeNotifierProvider<AppStateProvider>.value(
          value: _appStateProvider,
        ),

        // Wake word provider with access to app state
        ChangeNotifierProvider<WakeWordProvider>(
          create: (_) => WakeWordProvider(_appStateProvider),
        ),

        // Wake word service
        ChangeNotifierProvider<WakeWordService>(
          create: (_) =>
              WakeWordService(onWakeWordDetected: _onWakeWordDetected),
        ),
      ],
      child: MaterialApp.router(
        title: 'ShopAgent',
        theme: AppTheme.lightTheme,
        routerConfig: appRouter,
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
