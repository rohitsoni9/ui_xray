import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'xray_models.dart';

/// Bounded in-memory registry that flattens API JSON payloads and performs
/// route-aware reverse lookups from rendered UI strings.
class ProvenanceRegistry {
  ProvenanceRegistry({
    this.maxEntries = 1500,
    this.allowInRelease = false,
    bool forceEnableForTesting = false,
  }) : _forceEnableForTesting = forceEnableForTesting;

  static final ProvenanceRegistry instance = ProvenanceRegistry();

  final int maxEntries;

  /// Allows provenance indexing and lookups in profile and release builds.
  ///
  /// Defaults to `false` for security and zero production overhead.
  bool allowInRelease;
  final bool _forceEnableForTesting;

  final ListQueue<ProvenanceEntry> _entries = ListQueue<ProvenanceEntry>();
  final Map<String, List<ProvenanceEntry>> _exactIndex =
      <String, List<ProvenanceEntry>>{};

  String _currentRoute = '/';
  int _sequenceCounter = 0;

  bool get _isEnabled => kDebugMode || allowInRelease || _forceEnableForTesting;

  String get currentRoute => _currentRoute;

  set currentRoute(String value) {
    if (!_isEnabled) {
      return;
    }
    _currentRoute = value.isEmpty ? '/' : value;
  }

  int get entryCount => _entries.length;

  /// Flattens [data] into dot/bracket key paths and indexes all primitive values.
  void recordResponse({
    required String method,
    required String baseUrl,
    required String path,
    required String fullUrl,
    int? statusCode,
    required dynamic data,
    DateTime? timestamp,
    String? routeName,
    int? durationMs,
  }) {
    if (!_isEnabled || data == null) {
      return;
    }
    final DateTime recordedAt = timestamp ?? DateTime.now();
    final String activeRoute = routeName ?? _currentRoute;
    final Map<String, String> flattened = <String, String>{};
    _flattenJson(data, '', flattened);

    for (final MapEntry<String, String> item in flattened.entries) {
      final String rawValue = item.value;
      if (rawValue.isEmpty || rawValue.length > 500) {
        continue;
      }
      final ProvenanceEntry entry = ProvenanceEntry(
        method: method.toUpperCase(),
        baseUrl: baseUrl,
        path: path,
        fullUrl: fullUrl,
        statusCode: statusCode,
        timestamp: recordedAt,
        routeName: activeRoute,
        jsonPath: item.key,
        rawValue: rawValue,
        normalizedValue: normalizeValue(rawValue),
        sequence: ++_sequenceCounter,
        durationMs: durationMs,
      );
      _addEntry(entry);
    }
  }

  /// Convenience helper for non-Dio HTTP clients (such as `package:http` or
  /// `dart:io` `HttpClient`) to index a raw JSON string or decoded payload.
  void recordRawJsonResponse({
    required String method,
    required Uri url,
    int? statusCode,
    required dynamic body,
    DateTime? timestamp,
    String? routeName,
    int? durationMs,
  }) {
    if (!_isEnabled || body == null) {
      return;
    }
    dynamic decoded = body;
    if (body is String) {
      final String trimmed = body.trimLeft();
      if (!trimmed.startsWith('{') && !trimmed.startsWith('[')) {
        return;
      }
      try {
        decoded = jsonDecode(body);
      } catch (_) {
        return;
      }
    }
    if (decoded is! Map && decoded is! List) {
      return;
    }
    final String baseUrl =
        url.hasAuthority ? '${url.scheme}://${url.authority}' : '';
    recordResponse(
      method: method,
      baseUrl: baseUrl,
      path: url.path,
      fullUrl: url.toString(),
      statusCode: statusCode,
      data: decoded,
      timestamp: timestamp,
      routeName: routeName,
      durationMs: durationMs,
    );
  }

  /// Looks up provenance matches for [query], ranking current-route and recent
  /// endpoints first, with a secondary normalized/substring partial fallback.
  List<ProvenanceMatch> lookup(
    String? query, {
    String? routeName,
    int maxResults = 5,
  }) {
    if (!_isEnabled || query == null) {
      return const <ProvenanceMatch>[];
    }
    final String trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const <ProvenanceMatch>[];
    }
    final String activeRoute = routeName ?? _currentRoute;

    final List<ProvenanceEntry>? exactBucket = _exactIndex[trimmed];
    if (exactBucket != null && exactBucket.isNotEmpty) {
      final List<ProvenanceEntry> sorted =
          List<ProvenanceEntry>.from(exactBucket)
            ..sort((ProvenanceEntry a, ProvenanceEntry b) =>
                _compareEntries(a, b, activeRoute));
      return _deduplicateAndConvert(
        sorted,
        MatchConfidence.exact,
        maxResults,
      );
    }

    final String normalizedQuery = normalizeValue(trimmed);
    if (normalizedQuery.length < 2) {
      return const <ProvenanceMatch>[];
    }

    final List<ProvenanceEntry> partialCandidates = <ProvenanceEntry>[];
    for (final ProvenanceEntry entry in _entries) {
      if (_isPartialMatch(trimmed, normalizedQuery, entry)) {
        partialCandidates.add(entry);
      }
    }

    if (partialCandidates.isEmpty) {
      return const <ProvenanceMatch>[];
    }

    partialCandidates.sort((ProvenanceEntry a, ProvenanceEntry b) {
      final int routeAndRecency = _compareEntries(a, b, activeRoute);
      if (a.routeName == activeRoute && b.routeName != activeRoute) {
        return -1;
      }
      if (b.routeName == activeRoute && a.routeName != activeRoute) {
        return 1;
      }
      final int lengthDiff = b.rawValue.length.compareTo(a.rawValue.length);
      if (lengthDiff != 0) {
        return lengthDiff;
      }
      return routeAndRecency;
    });

    return _deduplicateAndConvert(
      partialCandidates,
      MatchConfidence.partial,
      maxResults,
    );
  }

  void clear() {
    _entries.clear();
    _exactIndex.clear();
    _sequenceCounter = 0;
  }

  /// Normalizes strings for resilient partial matching across formatted dates,
  /// currencies, and phone numbers.
  static String normalizeValue(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[\$€£¥,\(\)\-\+\s]+'), '')
        .trim();
  }

  void _addEntry(ProvenanceEntry entry) {
    _entries.addLast(entry);
    _exactIndex
        .putIfAbsent(entry.rawValue, () => <ProvenanceEntry>[])
        .add(entry);

    while (_entries.length > maxEntries) {
      final ProvenanceEntry evicted = _entries.removeFirst();
      final List<ProvenanceEntry>? bucket = _exactIndex[evicted.rawValue];
      if (bucket != null) {
        bucket.remove(evicted);
        if (bucket.isEmpty) {
          _exactIndex.remove(evicted.rawValue);
        }
      }
    }
  }

  void _flattenJson(
    dynamic node,
    String prefix,
    Map<String, String> out,
  ) {
    if (node is Map) {
      for (final MapEntry<dynamic, dynamic> entry in node.entries) {
        final String key = entry.key.toString();
        final String nextPath = prefix.isEmpty ? key : '$prefix.$key';
        _flattenJson(entry.value, nextPath, out);
      }
      return;
    }

    if (node is List) {
      for (int i = 0; i < node.length; i++) {
        final String nextPath = prefix.isEmpty ? '[$i]' : '$prefix[$i]';
        _flattenJson(node[i], nextPath, out);
      }
      return;
    }

    if (node is String || node is num || node is bool) {
      if (prefix.isNotEmpty) {
        out[prefix] = node.toString();
      }
    }
  }

  int _compareEntries(
    ProvenanceEntry a,
    ProvenanceEntry b,
    String activeRoute,
  ) {
    final bool aMatchesRoute = a.routeName == activeRoute;
    final bool bMatchesRoute = b.routeName == activeRoute;
    if (aMatchesRoute != bMatchesRoute) {
      return aMatchesRoute ? -1 : 1;
    }
    return b.sequence.compareTo(a.sequence);
  }

  bool _isPartialMatch(
    String trimmedQuery,
    String normalizedQuery,
    ProvenanceEntry entry,
  ) {
    if (entry.rawValue.length < 2 || entry.normalizedValue.length < 2) {
      return false;
    }
    if (entry.normalizedValue == normalizedQuery) {
      return true;
    }
    if (entry.normalizedValue.length >= 3 &&
        normalizedQuery.contains(entry.normalizedValue)) {
      return true;
    }
    if (normalizedQuery.length >= 3 &&
        entry.normalizedValue.contains(normalizedQuery)) {
      return true;
    }
    if (entry.rawValue.length >= 3 &&
        trimmedQuery.toLowerCase().contains(entry.rawValue.toLowerCase())) {
      return true;
    }
    return false;
  }

  List<ProvenanceMatch> _deduplicateAndConvert(
    List<ProvenanceEntry> entries,
    MatchConfidence confidence,
    int maxResults,
  ) {
    final Set<String> seen = <String>{};
    final List<ProvenanceMatch> matches = <ProvenanceMatch>[];
    for (final ProvenanceEntry entry in entries) {
      final String key = '${entry.method}:${entry.fullUrl}:${entry.jsonPath}';
      if (seen.add(key)) {
        matches.add(ProvenanceMatch(entry: entry, confidence: confidence));
        if (matches.length >= maxResults) {
          break;
        }
      }
    }
    return matches;
  }
}
