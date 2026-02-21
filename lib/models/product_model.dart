import 'package:flutter/foundation.dart';
import 'package:shopagent_app/models/reverse_search_result_model.dart';

/// Product model representing a single product item returned by the backend API
@immutable
class ProductModel {
  final String id;
  final String title;
  final double price;
  final String imageUrl;
  final String source;
  final double rating;
  final String description;
  final String category;

  const ProductModel({
    required this.id,
    required this.title,
    required this.price,
    required this.imageUrl,
    required this.source,
    required this.rating,
    required this.description,
    required this.category,
  });

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    return ProductModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      price: (json['price'] is num) ? (json['price'] as num).toDouble() : 0.0,
      imageUrl:
          json['imageUrl']?.toString() ?? json['image_url']?.toString() ?? '',
      source: json['source']?.toString() ?? '',
      rating: (json['rating'] is num)
          ? (json['rating'] as num).toDouble()
          : 0.0,
      description: json['description']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'price': price,
    'imageUrl': imageUrl,
    'source': source,
    'rating': rating,
    'description': description,
    'category': category,
  };
}

/// Response wrapper for product search
@immutable
class ProductSearchResponse {
  final List<ProductModel> products;
  final String requestId;
  final List<ReverseSearchResultModel>
  reverseResults; // ReverseSearchResultModel list

  const ProductSearchResponse({
    required this.products,
    required this.requestId,
    this.reverseResults = const [],
  });
}
