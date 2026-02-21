import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/status.dart' as ws_status;

/// WebSocket message representing progress or detection updates
@immutable
class DetectionProgressEvent {
  final String type; // e.g., 'progress', 'detection', 'completed'
  final Map<String, dynamic> data;

  const DetectionProgressEvent({required this.type, required this.data});

  factory DetectionProgressEvent.fromJson(Map<String, dynamic> json) {
    return DetectionProgressEvent(
      type: json['type']?.toString() ?? 'unknown',
      data: (json['data'] as Map<String, dynamic>?) ?? <String, dynamic>{},
    );
  }
}

/// Service for connecting to the backend progress WebSocket
class WsService {
  WebSocketChannel? _channel;

  String get _wsBaseUrl => dotenv.env['WS_BASE_URL'] ?? 'ws://10.0.2.2:8000';

  void connect({
    required String requestId,
    required void Function(DetectionProgressEvent event) onEvent,
    void Function(Object error)? onError,
    VoidCallback? onDone,
  }) {
    final uri = Uri.parse('$_wsBaseUrl/v1/ws/progress/$requestId');
    if (kDebugMode) {
      debugPrint('🔌 WS connecting to: ' + uri.toString());
    }
    _channel = WebSocketChannel.connect(uri);

    _channel!.stream.listen(
      (message) {
        try {
          final text = message is String
              ? message
              : utf8.decode(message as List<int>);
          final map = json.decode(text) as Map<String, dynamic>;
          // Normalize to { type, data }
          final type = (map['event'] ?? map['type'] ?? 'unknown').toString();
          final data = Map<String, dynamic>.from(map);
          data.remove('event');
          data.remove('type');

          if (kDebugMode) {
            final keys = data.keys.join(', ');
            String previewValue = '';
            // Try to pick a representative value to preview without flooding logs
            for (final entry in data.entries) {
              final value = entry.value;
              if (value is String && value.length > 0) {
                previewValue =
                    value.substring(
                      0,
                      value.length > 160 ? 160 : value.length,
                    ) +
                    (value.length > 160 ? '…' : '');
                break;
              }
            }
            debugPrint('🔌 WS event: ' + type + ' | keys=[' + keys + ']');
            if (previewValue.isNotEmpty) {
              debugPrint('🔌 WS preview: ' + previewValue);
            }
          }

          // Debug: inspect visualization_complete payload without flooding logs
          if (kDebugMode && type == 'visualization_complete') {
            try {
              final masked = data['masked_image_base64'];
              final maskedLen = masked is String ? masked.length : 0;
              final preview = masked is String
                  ? masked.substring(
                      0,
                      masked.length > 120 ? 120 : masked.length,
                    )
                  : '';

              final sanitized = Map<String, dynamic>.from(data);
              if (sanitized.containsKey('masked_image_base64')) {
                sanitized['masked_image_base64'] =
                    '<base64 length: ' + maskedLen.toString() + '>';
              }

              debugPrint(
                '🔎 visualization_complete keys: ' + data.keys.join(', '),
              );
              if (masked is String) {
                debugPrint(
                  '🔎 masked_image_base64 length: ' + maskedLen.toString(),
                );
                debugPrint(
                  '🔎 masked_image_base64 preview: ' +
                      preview +
                      (maskedLen > preview.length ? '…' : ''),
                );
              }
              debugPrint(
                '🔎 visualization_complete payload (sanitized): ' +
                    jsonEncode(sanitized),
              );
            } catch (_) {
              // best-effort debug logging only
            }
          }
          onEvent(DetectionProgressEvent(type: type, data: data));
        } catch (_) {
          // ignore malformed
        }
      },
      onError: (error) {
        if (kDebugMode) {
          debugPrint('🔌 WS error: ' + error.toString());
        }
        if (onError != null) onError(error);
      },
      onDone: () {
        if (kDebugMode) {
          debugPrint('🔌 WS stream closed');
        }
        if (onDone != null) onDone();
      },
    );
  }

  void close([int? code, String? reason]) {
    _channel?.sink.close(code ?? ws_status.normalClosure, reason);
    _channel = null;
    if (kDebugMode) {
      debugPrint(
        '🔌 WS close requested: code=' +
            (code?.toString() ?? ws_status.normalClosure.toString()) +
            (reason != null ? ', reason=' + reason : ''),
      );
    }
  }
}
