import 'package:flutter/material.dart';
import 'package:shopagent_app/themes/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shopagent_app/providers/app_state_provider.dart';
import 'package:shopagent_app/models/product_model.dart';
import 'package:shopagent_app/models/reverse_search_result_model.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:typed_data';

/// Service for managing product-related operations (category mapping only)
class ProductService {
  IconData getCategoryIcon(String category) {
    switch (category.toLowerCase()) {
      case 'electronics':
        return Icons.devices;
      case 'audio':
        return Icons.headphones;
      case 'wearable':
        return Icons.watch;
      case 'speaker':
        return Icons.speaker;
      case 'kitchen':
        return Icons.kitchen;
      case 'furniture':
        return Icons.chair;
      case 'clothing':
        return Icons.checkroom;
      default:
        return Icons.shopping_bag;
    }
  }
}

/// Main results popup widget
class ResultsPopup extends StatefulWidget {
  final ProductService _productService;
  final List<ProductModel> products;
  final List<ReverseSearchResultModel> reverseResults;

  ResultsPopup({
    super.key,
    required this.products,
    this.reverseResults = const [],
    ProductService? productService,
  }) : _productService = productService ?? ProductService();

  /// Static method to show this bottom sheet
  static Future<void> show(
    BuildContext context, {
    ProductService? productService,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          ResultsPopup(products: const [], productService: productService),
    );
  }

  @override
  State<ResultsPopup> createState() => _ResultsPopupState();
}

class _ResultsPopupState extends State<ResultsPopup> {
  @override
  void initState() {
    super.initState();

    // Ensure the app state is reset to prevent infinite loops
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final appState = Provider.of<AppStateProvider>(context, listen: false);
      appState.setListening(false);
      appState.setOverlayShown(false);
      debugPrint('📋 RESULTS INIT - Reset app state to prevent loops');
    });
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return _ResultsSheetContainer(
          scrollController: scrollController,
          products: widget.products,
          reverseResults: widget.reverseResults,
          productService: widget._productService,
        );
      },
    );
  }

  @override
  void dispose() {
    debugPrint('📋 RESULTS DISPOSE - Results popup being disposed');

    // Do NOT restart wake word detection here - it's already handled in the overlay onClose
    // This prevents duplicate reinitialization attempts
    debugPrint(
      '📋 RESULTS DISPOSE - Not reinitializing wake word service here (handled by overlay)',
    );

    super.dispose();
  }
}

/// Container widget for the results sheet - separating layout from logic
class _ResultsSheetContainer extends StatelessWidget {
  final ScrollController scrollController;
  final List<ProductModel> products;
  final List<ReverseSearchResultModel> reverseResults;
  final ProductService productService;

  const _ResultsSheetContainer({
    required this.scrollController,
    required this.products,
    required this.reverseResults,
    required this.productService,
  });

  @override
  Widget build(BuildContext context) {
    final appState = Provider.of<AppStateProvider>(context);
    final maskedBytes = appState.maskedImageBytes;
    final isLoading = appState.isSearchingProducts;
    final reverse = appState.reverseResults.isNotEmpty
        ? appState.reverseResults.cast<ReverseSearchResultModel>()
        : reverseResults;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 10, spreadRadius: 2),
        ],
      ),
      child: Column(
        children: [
          const _DragHandle(),
          _ResultsHeader(
            productCount: reverse.isNotEmpty ? reverse.length : products.length,
          ),
          const Divider(height: 1),
          if (maskedBytes != null)
            _CollapsibleMaskedHeader(
              maskedBytes: maskedBytes,
              scrollController: scrollController,
            ),
          Expanded(
            child: isLoading
                ? _LoadingSection()
                : (reverse.isNotEmpty
                      ? ReverseResultsGrid(
                          scrollController: scrollController,
                          results: reverse,
                        )
                      : _ProductsList(
                          scrollController: scrollController,
                          products: products,
                          productService: productService,
                        )),
          ),
        ],
      ),
    );
  }
}

/// Drag handle at the top of the bottom sheet
class _DragHandle extends StatelessWidget {
  const _DragHandle();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      width: 40,
      height: 4,
      decoration: BoxDecoration(
        color: Colors.grey[300],
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }
}

/// Header showing search results title and count
class _ResultsHeader extends StatelessWidget {
  final int productCount;

  const _ResultsHeader({required this.productCount});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Search Results',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: AppTheme.textDark,
            ),
          ),
          Text(
            '$productCount results found',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppTheme.textDark.withAlpha(153),
            ),
          ),
        ],
      ),
    );
  }
}

/// Collapsible masked image header that keeps a centered square crop
class _CollapsibleMaskedHeader extends StatefulWidget {
  final Uint8List maskedBytes;
  final ScrollController scrollController;

  const _CollapsibleMaskedHeader({
    required this.maskedBytes,
    required this.scrollController,
  });

  @override
  State<_CollapsibleMaskedHeader> createState() =>
      _CollapsibleMaskedHeaderState();
}

class _CollapsibleMaskedHeaderState extends State<_CollapsibleMaskedHeader> {
  static const double _maxHeight = 320;
  static const double _minHeight = 120;
  double _currentHeight = _maxHeight;

  @override
  void initState() {
    super.initState();
    widget.scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    final offset = widget.scrollController.hasClients
        ? widget.scrollController.offset
        : 0.0;
    final target = (_maxHeight - offset).clamp(_minHeight, _maxHeight);
    if (target != _currentHeight) {
      setState(() => _currentHeight = target);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      height: _currentHeight,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;
            final side = width < height ? width : height;
            return Center(
              child: SizedBox(
                width: side,
                height: side,
                child: Image.memory(
                  widget.maskedBytes,
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LoadingSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          CircularProgressIndicator(),
          SizedBox(height: 12),
          Text('Searching products...'),
        ],
      ),
    );
  }
}

class ReverseResultsGrid extends StatelessWidget {
  final ScrollController scrollController;
  final List<ReverseSearchResultModel> results;

  const ReverseResultsGrid({
    super.key,
    required this.scrollController,
    required this.results,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      controller: scrollController,
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.72,
      ),
      itemCount: results.length,
      itemBuilder: (context, index) {
        final item = results[index];
        return _ReverseResultCard(item: item);
      },
    );
  }
}

class _ReverseResultCard extends StatelessWidget {
  final ReverseSearchResultModel item;

  const _ReverseResultCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        label:
            'Open result from ' +
            (item.source.isNotEmpty ? item.source : 'link'),
        child: InkWell(
          onTap: () async {
            final uri = Uri.tryParse(item.linkUrl);
            if (uri != null) {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            }
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 1.2,
                child: item.thumbnailUrl.isNotEmpty
                    ? Image.network(item.thumbnailUrl, fit: BoxFit.cover)
                    : Container(
                        color: Colors.grey.shade200,
                        child: const Center(
                          child: Icon(Icons.image_not_supported),
                        ),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.public, size: 12, color: Colors.grey),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            item.source,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[700],
                            ),
                          ),
                        ),
                      ],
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
}

/// List of product cards with load more button
class _ProductsList extends StatelessWidget {
  final ScrollController scrollController;
  final List<ProductModel> products;
  final ProductService productService;

  const _ProductsList({
    required this.scrollController,
    required this.products,
    required this.productService,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      physics: const BouncingScrollPhysics(),
      itemCount: products.length + 1, // +1 for "Load More" button
      itemBuilder: (context, index) {
        if (index == products.length) {
          return const _LoadMoreButton();
        }
        return ProductCard(
          product: products[index],
          getCategoryIcon: productService.getCategoryIcon,
        );
      },
    );
  }
}

/// Load more button at the end of the list
class _LoadMoreButton extends StatelessWidget {
  const _LoadMoreButton();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: OutlinedButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.refresh),
          label: const Text('Load More'),
        ),
      ),
    );
  }
}

/// Reusable product card widget
class ProductCard extends StatelessWidget {
  final ProductModel product;
  final IconData Function(String) getCategoryIcon;

  const ProductCard({
    super.key,
    required this.product,
    required this.getCategoryIcon,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () {
          // For now, just print the product that was tapped
          debugPrint('Product tapped: ${product.title}');
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ProductImage(categoryIcon: getCategoryIcon(product.category)),
              const SizedBox(width: 12),
              Expanded(child: _ProductDetails(product: product)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Product image with category icon
class _ProductImage extends StatelessWidget {
  final IconData categoryIcon;

  const _ProductImage({required this.categoryIcon});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 80,
        height: 80,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.primaryColor.withAlpha(26),
              AppTheme.secondaryColor.withAlpha(26),
            ],
          ),
        ),
        child: Center(
          child: Icon(categoryIcon, size: 40, color: AppTheme.primaryColor),
        ),
      ),
    );
  }
}

/// Product details section
class _ProductDetails extends StatelessWidget {
  final ProductModel product;

  const _ProductDetails({required this.product});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          product.title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        _ProductSource(source: product.source),
        const SizedBox(height: 4),
        _RatingStars(rating: product.rating),
        const SizedBox(height: 8),
        _PriceAndActionRow(price: product.price),
      ],
    );
  }
}

/// Product source with icon
class _ProductSource extends StatelessWidget {
  final String source;

  const _ProductSource({required this.source});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.shopping_bag_outlined, size: 12, color: Colors.grey),
        const SizedBox(width: 4),
        Text(source, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
      ],
    );
  }
}

/// Rating stars visualization
class _RatingStars extends StatelessWidget {
  final double rating;

  const _RatingStars({required this.rating});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (int i = 0; i < 5; i++)
          Icon(
            i < rating.floor()
                ? Icons.star
                : (i == rating.floor() && rating % 1 > 0)
                ? Icons.star_half
                : Icons.star_border,
            size: 14,
            color: Colors.amber,
          ),
        const SizedBox(width: 4),
        Text(
          rating.toString(),
          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
        ),
      ],
    );
  }
}

/// Price and action button row
class _PriceAndActionRow extends StatelessWidget {
  final double price;

  const _PriceAndActionRow({required this.price});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          '\$${price.toStringAsFixed(2)}',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        ElevatedButton(
          onPressed: () {},
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text('View'),
        ),
      ],
    );
  }
}
