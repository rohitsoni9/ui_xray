import 'package:flutter/widgets.dart';

/// Indicates whether a provenance match was exact or normalized/substring.
enum MatchConfidence {
  exact,
  partial,
}

/// A single flattened primitive value indexed from a backend API response.
class ProvenanceEntry {
  const ProvenanceEntry({
    required this.method,
    required this.baseUrl,
    required this.path,
    required this.fullUrl,
    required this.statusCode,
    required this.timestamp,
    required this.routeName,
    required this.jsonPath,
    required this.rawValue,
    required this.normalizedValue,
    required this.sequence,
    this.durationMs,
  });

  final String method;
  final String baseUrl;
  final String path;
  final String fullUrl;
  final int? statusCode;
  final DateTime timestamp;
  final String routeName;
  final String jsonPath;
  final String rawValue;
  final String normalizedValue;
  final int sequence;
  final int? durationMs;
}

/// A ranked provenance match paired with its match confidence.
class ProvenanceMatch {
  const ProvenanceMatch({
    required this.entry,
    required this.confidence,
  });

  final ProvenanceEntry entry;
  final MatchConfidence confidence;

  bool get isPartial => confidence == MatchConfidence.partial;
}

/// Complete inspection metadata for a hovered or tapped widget.
class WidgetInspectionResult {
  const WidgetInspectionResult({
    required this.boundingBox,
    required this.widgetType,
    this.displayValue,
    this.sourceFile,
    this.sourceLine,
    this.sourceColumn,
    this.textStyle,
    this.iconCodePoint,
    this.iconFontFamily,
    this.imageSource,
    this.provenanceMatches = const <ProvenanceMatch>[],
  });

  final Rect boundingBox;
  final String widgetType;
  final String? displayValue;
  final String? sourceFile;
  final int? sourceLine;
  final int? sourceColumn;
  final TextStyle? textStyle;
  final int? iconCodePoint;
  final String? iconFontFamily;
  final String? imageSource;
  final List<ProvenanceMatch> provenanceMatches;

  String? get formattedSourceLocation {
    if (sourceFile == null || sourceFile!.isEmpty) {
      return null;
    }
    if (sourceLine != null) {
      return '$sourceFile:$sourceLine';
    }
    return sourceFile;
  }
}
