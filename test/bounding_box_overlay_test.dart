import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopagent_app/widgets/bounding_box_overlay.dart';

void main() {
  testWidgets('BoundingBoxOverlay displays properly', (
    WidgetTester tester,
  ) async {
    // Mock boxes for testing
    final mockBoxes = [
      const BoundingBox(
        x: 0.2,
        y: 0.3,
        width: 0.4,
        height: 0.3,
        label: "Test",
        confidence: 0.95,
      ),
    ];

    // Test image (use a local asset for tests)
    const testImage = 'assets/test_image.jpg';

    // Create a test app with the overlay
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BoundingBoxOverlay(
            imageUrl: testImage,
            boundingBoxes: mockBoxes,
            isNetworkImage: false,
          ),
        ),
      ),
    );

    // Wait for image to load
    await tester.pumpAndSettle();

    // Verify overlay exists
    expect(find.byType(BoundingBoxOverlay), findsOneWidget);

    // Verify label is displayed
    expect(find.text('Test (95%)'), findsOneWidget);
  });
}
