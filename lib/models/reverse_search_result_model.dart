import 'package:flutter/foundation.dart';

@immutable
class ReverseSearchResultModel {
  final String title;
  final String thumbnailUrl;
  final String source;
  final String linkUrl;

  const ReverseSearchResultModel({
    required this.title,
    required this.thumbnailUrl,
    required this.source,
    required this.linkUrl,
  });

  factory ReverseSearchResultModel.fromJson(Map<String, dynamic> json) {
    // Accept multiple possible key names defensively
    final String title = json['title']?.toString() ?? '';
    final String link =
        json['link']?.toString() ?? json['url']?.toString() ?? '';
    final String source =
        json['source']?.toString() ?? json['domain']?.toString() ?? '';
    final String thumb =
        json['thumbnail']?.toString() ??
        json['thumbnail_url']?.toString() ??
        json['image']?.toString() ??
        '';
    return ReverseSearchResultModel(
      title: title,
      thumbnailUrl: thumb,
      source: source,
      linkUrl: link,
    );
  }
}
