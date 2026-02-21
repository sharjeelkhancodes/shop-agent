import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shopagent_app/models/product_model.dart';
import 'package:shopagent_app/models/reverse_search_result_model.dart';

/// Service responsible for HTTP communication with the backend API
class ApiService {
  final http.Client _httpClient;
  final String _baseUrl;

  ApiService({http.Client? client})
    : _httpClient = client ?? http.Client(),
      _baseUrl = dotenv.env['API_BASE_URL'] ?? 'http://127.0.0.1:8000';

  /// Sends a multipart POST to the backend with image bytes, prompt, and requestId
  /// Returns the list of products from the response
  Future<ProductSearchResponse> submitSearch({
    required Uint8List imageBytes,
    required String prompt,
    required String requestId,
  }) async {
    final uri = Uri.parse('$_baseUrl/v1/detect');

    final request = http.MultipartRequest('POST', uri);
    request.fields['prompt'] = prompt;
    request.fields['request_id'] = requestId;
    request.fields['quality'] = 'accurate';
    request.files.add(
      http.MultipartFile.fromBytes(
        'image',
        imageBytes,
        filename: 'capture.jpg',
      ),
    );

    // Detailed request debug (debug builds only)
    if (kDebugMode) {
      final previewBytes = imageBytes.length > 48
          ? imageBytes.sublist(0, 48)
          : imageBytes;
      final previewB64 = base64Encode(previewBytes);
      debugPrint('⬆️ HTTP Request: POST ' + uri.toString());
      debugPrint(
        '⬆️ Fields: ' +
            jsonEncode({
              'prompt_length': prompt.length,
              'request_id': requestId,
              'quality': 'accurate',
            }),
      );
      debugPrint('⬆️ Image bytes: length=' + imageBytes.length.toString());
      debugPrint(
        '⬆️ Image base64 preview: ' +
            previewB64 +
            (imageBytes.length > previewBytes.length ? '…' : ''),
      );
    }

    final startedAt = DateTime.now();
    final streamed = await _httpClient.send(request);
    final response = await http.Response.fromStream(streamed);
    final finishedAt = DateTime.now();
    final elapsedMs = finishedAt.difference(startedAt).inMilliseconds;

    // Detailed response debug
    if (kDebugMode) {
      final bodyText = utf8.decode(response.bodyBytes);
      final bodyPreview = bodyText.length > 400
          ? bodyText.substring(0, 400) + '…'
          : bodyText;
      debugPrint(
        '⬇️ HTTP Response: ' +
            response.statusCode.toString() +
            ' (' +
            elapsedMs.toString() +
            ' ms)',
      );
      debugPrint('⬇️ Headers: ' + jsonEncode(response.headers));
      debugPrint('⬇️ Body length: ' + bodyText.length.toString());
      debugPrint('⬇️ Body preview: ' + bodyPreview);
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('API error: ${response.statusCode} ${response.body}');
    }

    final Map<String, dynamic> jsonMap = json.decode(
      utf8.decode(response.bodyBytes),
    );
    final List<dynamic> productsJson =
        (jsonMap['products'] as List<dynamic>? ?? []);
    final products = productsJson
        .map((p) => ProductModel.fromJson(p as Map<String, dynamic>))
        .toList(growable: false);

    // Parse reverse search results if present
    final reverseSearch = jsonMap['reverse_search'] as Map<String, dynamic>?;
    final List<dynamic> reverseJsonList =
        (reverseSearch != null
            ? reverseSearch['results'] as List<dynamic>?
            : null) ??
        const [];
    final reverseResults = reverseJsonList
        .map(
          (e) => ReverseSearchResultModel.fromJson(e as Map<String, dynamic>),
        )
        .toList(growable: false);

    return ProductSearchResponse(
      products: products,
      requestId: requestId,
      reverseResults: reverseResults,
    );
  }
}
