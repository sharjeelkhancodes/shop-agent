import 'package:flutter/material.dart';

/// Model representing a detected object's bounding box
class BoundingBox {
  /// Normalized left position (0.0 to 1.0)
  final double x;

  /// Normalized top position (0.0 to 1.0)
  final double y;

  /// Normalized width (0.0 to 1.0)
  final double width;

  /// Normalized height (0.0 to 1.0)
  final double height;

  /// Object label/name
  final String label;

  /// Detection confidence (0.0 to 1.0)
  final double confidence;

  /// Box color
  final Color color;

  const BoundingBox({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.label,
    required this.confidence,
    this.color = Colors.red,
  });

  /// Factory method to create a bounding box from pixel coordinates
  factory BoundingBox.fromPixels({
    required double left,
    required double top,
    required double width,
    required double height,
    required String label,
    required double confidence,
    required Size imageSize,
    Color color = Colors.red,
  }) {
    return BoundingBox(
      x: left / imageSize.width,
      y: top / imageSize.height,
      width: width / imageSize.width,
      height: height / imageSize.height,
      label: label,
      confidence: confidence,
      color: color,
    );
  }

  /// Get the label with confidence percentage
  String get labelWithConfidence => '$label (${(confidence * 100).toInt()}%)';

  /// Convert normalized coordinates to pixel coordinates based on container size
  Rect toPixelRect(Size containerSize) {
    return Rect.fromLTWH(
      x * containerSize.width,
      y * containerSize.height,
      width * containerSize.width,
      height * containerSize.height,
    );
  }
}

/// Custom painter that draws bounding boxes on the canvas
class BoundingBoxPainter extends CustomPainter {
  final List<BoundingBox> boundingBoxes;
  final bool drawCornerBrackets;
  final double strokeWidth;
  final double bracketLength;

  BoundingBoxPainter({
    required this.boundingBoxes,
    this.drawCornerBrackets = true,
    this.strokeWidth = 3.0,
    this.bracketLength = 15.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final box in boundingBoxes) {
      final rect = box.toPixelRect(size);
      _drawBox(canvas, rect, box.color);

      if (drawCornerBrackets) {
        _drawCornerBrackets(canvas, rect, box.color);
      }
    }
  }

  /// Draw the main box outline
  void _drawBox(Canvas canvas, Rect rect, Color color) {
    final paint = Paint()
      ..color = color.withAlpha(230)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    canvas.drawRect(rect, paint);
  }

  /// Draw L-shaped brackets at each corner for enhanced visibility
  void _drawCornerBrackets(Canvas canvas, Rect rect, Color color) {
    final paint = Paint()
      ..color = color.withAlpha(230)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth + 1.0;

    // Top-left corner
    canvas.drawLine(
      Offset(rect.left, rect.top + bracketLength),
      Offset(rect.left, rect.top),
      paint,
    );
    canvas.drawLine(
      Offset(rect.left, rect.top),
      Offset(rect.left + bracketLength, rect.top),
      paint,
    );

    // Top-right corner
    canvas.drawLine(
      Offset(rect.right - bracketLength, rect.top),
      Offset(rect.right, rect.top),
      paint,
    );
    canvas.drawLine(
      Offset(rect.right, rect.top),
      Offset(rect.right, rect.top + bracketLength),
      paint,
    );

    // Bottom-left corner
    canvas.drawLine(
      Offset(rect.left, rect.bottom - bracketLength),
      Offset(rect.left, rect.bottom),
      paint,
    );
    canvas.drawLine(
      Offset(rect.left, rect.bottom),
      Offset(rect.left + bracketLength, rect.bottom),
      paint,
    );

    // Bottom-right corner
    canvas.drawLine(
      Offset(rect.right - bracketLength, rect.bottom),
      Offset(rect.right, rect.bottom),
      paint,
    );
    canvas.drawLine(
      Offset(rect.right, rect.bottom),
      Offset(rect.right, rect.bottom - bracketLength),
      paint,
    );
  }

  @override
  bool shouldRepaint(BoundingBoxPainter oldDelegate) {
    return oldDelegate.boundingBoxes != boundingBoxes ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.drawCornerBrackets != drawCornerBrackets;
  }
}

/// Main overlay widget that combines image and bounding boxes
class BoundingBoxOverlay extends StatelessWidget {
  /// Image URL to display (can be network or asset)
  final String imageUrl;

  /// List of bounding boxes to display
  final List<BoundingBox> boundingBoxes;

  /// Callback when the image is tapped
  final Function(BoundingBox)? onBoxTap;

  /// Whether to display the object labels
  final bool showLabels;

  /// Whether the image is from network or assets
  final bool isNetworkImage;

  /// Background color for the semi-transparent overlay
  final Color overlayColor;

  const BoundingBoxOverlay({
    super.key,
    required this.imageUrl,
    required this.boundingBoxes,
    this.onBoxTap,
    this.showLabels = true,
    this.isNetworkImage = true,
    this.overlayColor = Colors.black12,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Stack(
        children: [
          // Base image
          AspectRatio(
            aspectRatio:
                16 /
                9, // Default aspect ratio, will be overridden when image loads
            child: isNetworkImage
                ? Image.network(
                    imageUrl,
                    fit: BoxFit.contain,
                    frameBuilder:
                        (context, child, frame, wasSynchronouslyLoaded) {
                          return child;
                        },
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return _buildImagePlaceholder();
                    },
                  )
                : Image.asset(imageUrl, fit: BoxFit.contain),
          ),

          // Semi-transparent overlay
          Positioned.fill(child: Container(color: overlayColor)),

          // Bounding box layer
          Positioned.fill(
            child: GestureDetector(
              onTapUp: (details) => _handleTap(context, details),
              child: CustomPaint(
                painter: BoundingBoxPainter(boundingBoxes: boundingBoxes),
                child: Container(),
              ),
            ),
          ),

          // Labels layer
          if (showLabels) Positioned.fill(child: _buildLabelsLayer(context)),
        ],
      ),
    );
  }

  /// Build the placeholder shown while the image is loading
  Widget _buildImagePlaceholder() {
    return Container(
      color: Colors.grey[300],
      child: const Center(child: CircularProgressIndicator()),
    );
  }

  /// Handle tap on the overlay to detect which box was tapped
  void _handleTap(BuildContext context, TapUpDetails details) {
    if (onBoxTap == null) return;

    final RenderBox renderBox = context.findRenderObject() as RenderBox;
    final size = renderBox.size;
    final position = details.localPosition;

    // Check if any bounding box was tapped
    for (final box in boundingBoxes) {
      final rect = box.toPixelRect(size);
      if (rect.contains(position)) {
        onBoxTap!(box);
        break;
      }
    }
  }

  /// Build label widgets for each bounding box
  Widget _buildLabelsLayer(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          children: boundingBoxes.map((box) {
            final rect = box.toPixelRect(constraints.biggest);
            return Positioned(
              left: rect.left,
              top: rect.top - 24,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: box.color.withAlpha(230),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  box.labelWithConfidence,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

/// Demo screen to showcase the bounding box overlay
class BoundingBoxDemoScreen extends StatefulWidget {
  const BoundingBoxDemoScreen({super.key});

  @override
  State<BoundingBoxDemoScreen> createState() => _BoundingBoxDemoScreenState();
}

class _BoundingBoxDemoScreenState extends State<BoundingBoxDemoScreen> {
  bool _showOverlay = true;

  // Sample demo image from Unsplash
  final String _testImageUrl =
      'https://images.unsplash.com/photo-1486312338219-ce68d2c6f44d?w=800';

  // Mock bounding boxes for demonstration
  final List<BoundingBox> _mockBoxes = [
    const BoundingBox(
      x: 0.2,
      y: 0.3,
      width: 0.4,
      height: 0.3,
      label: "Laptop",
      confidence: 0.95,
      color: Colors.red,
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
    const BoundingBox(
      x: 0.1,
      y: 0.7,
      width: 0.2,
      height: 0.15,
      label: "Mouse",
      confidence: 0.76,
      color: Colors.blue,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Object Detection Demo')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              // Detection overlay
              Expanded(
                child: _showOverlay
                    ? BoundingBoxOverlay(
                        imageUrl: _testImageUrl,
                        boundingBoxes: _mockBoxes,
                        onBoxTap: _handleBoxTap,
                      )
                    : Image.network(_testImageUrl, fit: BoxFit.contain),
              ),

              // Controls
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Toggle Overlay:'),
                    const SizedBox(width: 8),
                    Switch(
                      value: _showOverlay,
                      onChanged: (value) {
                        setState(() {
                          _showOverlay = value;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleBoxTap(BoundingBox box) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Tapped: ${box.labelWithConfidence}'),
        duration: const Duration(seconds: 1),
      ),
    );
  }
}
