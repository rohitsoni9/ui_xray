import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/provenance_registry.dart';

/// Zero-touch [Interceptor] that indexes Dio HTTP response payloads into
/// [ProvenanceRegistry] in debug builds.
class XrayDioInterceptor extends Interceptor {
  XrayDioInterceptor({
    ProvenanceRegistry? registry,
    this.enabled = true,
    this.allowInRelease = false,
  }) : _registry = registry ?? ProvenanceRegistry.instance {
    if (allowInRelease) {
      _registry.allowInRelease = true;
    }
  }

  final ProvenanceRegistry _registry;
  final bool enabled;

  /// Allows indexing Dio responses in profile and release builds.
  final bool allowInRelease;

  static const String _startTimeExtraKey = '_ui_xray_start_time_ms';

  bool get _isEnabled => enabled && (kDebugMode || allowInRelease);

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) {
    if (_isEnabled) {
      options.extra[_startTimeExtraKey] = DateTime.now().millisecondsSinceEpoch;
    }
    super.onRequest(options, handler);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    if (_isEnabled) {
      final dynamic payload = _extractJsonPayload(response.data);
      if (payload != null) {
        final RequestOptions request = response.requestOptions;
        final Object? startMs = request.extra[_startTimeExtraKey];
        final int? durationMs = startMs is int
            ? (DateTime.now().millisecondsSinceEpoch - startMs)
                .clamp(0, 1 << 30)
            : null;
        _registry.recordResponse(
          method: request.method,
          baseUrl: request.baseUrl,
          path: request.path,
          fullUrl: request.uri.toString(),
          statusCode: response.statusCode,
          data: payload,
          durationMs: durationMs,
        );
      }
    }
    super.onResponse(response, handler);
  }

  dynamic _extractJsonPayload(dynamic data) {
    if (data is Map || data is List) {
      return data;
    }
    if (data is String && data.isNotEmpty) {
      final String trimmed = data.trimLeft();
      if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
        try {
          return jsonDecode(data);
        } catch (_) {
          return null;
        }
      }
    }
    return null;
  }
}
