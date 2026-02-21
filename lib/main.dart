import 'package:flutter/material.dart';
import 'package:shopagent_app/app.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shopagent_app/services/background_wake_word_service.dart';
// import 'package:shopagent_app/widgets/bounding_box_overlay.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

// This is the entry point for the background isolate
@pragma('vm:entry-point')
void backgroundWakeWordEntrypoint() {
  // Initialize WidgetsFlutterBinding
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize the background wake word detection
  BackgroundWakeWordService.initializeBackgroundDetection();
}

void main() async {
  await dotenv.load(fileName: ".env");
  WidgetsFlutterBinding.ensureInitialized();

  // To test the BoundingBoxDemoScreen directly, uncomment this line:
  // runApp(const MaterialApp(home: BoundingBoxDemoScreen()));

  // Normal app initialization
  runApp(const ShopAgentApp());
}
