import 'package:go_router/go_router.dart';
import 'package:shopagent_app/screens/home_screen.dart';
import 'package:shopagent_app/widgets/bounding_box_overlay.dart';
import 'package:shopagent_app/main.dart';

final appRouter = GoRouter(
  navigatorKey: navigatorKey,
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
    GoRoute(
      path: '/bounding-box-demo',
      builder: (context, state) => const BoundingBoxDemoScreen(),
    ),
  ],
);
