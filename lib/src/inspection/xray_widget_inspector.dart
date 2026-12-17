import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../core/provenance_registry.dart';
import '../core/xray_models.dart';

/// Performs hit-testing and debug metadata extraction on the widget tree.
class XrayWidgetInspector {
  XrayWidgetInspector({
    ProvenanceRegistry? registry,
    this.allowInRelease = false,
  }) : _registry = registry ?? ProvenanceRegistry.instance;

  final ProvenanceRegistry _registry;

  /// Allows hit-testing and RenderBox inspection in profile and release builds.
  final bool allowInRelease;

  WidgetInspectionResult? inspectAt({
    required GlobalKey rootKey,
    required Offset globalPosition,
  }) {
    if (!kDebugMode && !allowInRelease) {
      return null;
    }

    final RenderObject? rootRender = rootKey.currentContext?.findRenderObject();
    if (rootRender is! RenderBox ||
        !rootRender.attached ||
        !rootRender.hasSize) {
      return null;
    }

    final Offset localPosition = rootRender.globalToLocal(globalPosition);
    if (!rootRender.size.contains(localPosition)) {
      return null;
    }

    final BoxHitTestResult hitResult = BoxHitTestResult();
    rootRender.hitTest(hitResult, position: localPosition);

    _InspectedTarget? bestTarget;
    for (final HitTestEntry entry in hitResult.path) {
      final Object target = entry.target;
      if (target is! RenderBox || !target.attached || !target.hasSize) {
        continue;
      }
      if (target == rootRender) {
        continue;
      }
      final Object? creator = target.debugCreator;
      final _InspectedTarget? candidate = creator is DebugCreator
          ? _resolveTarget(creator.element, target)
          : (allowInRelease ? _resolveRenderBoxFallback(target) : null);
      if (candidate != null) {
        if (candidate.isSpecialized) {
          bestTarget = candidate;
          break;
        }
        bestTarget ??= candidate;
      }
    }

    if (bestTarget == null) {
      return null;
    }

    final _SourceLocation? sourceLocation = bestTarget.element != null
        ? _extractSourceLocation(bestTarget.element!)
        : null;
    final String? lookupQuery =
        bestTarget.displayValue ?? bestTarget.imageSource;
    final List<ProvenanceMatch> matches = lookupQuery != null
        ? _registry.lookup(lookupQuery)
        : const <ProvenanceMatch>[];

    return WidgetInspectionResult(
      boundingBox: bestTarget.boundingBox,
      widgetType: bestTarget.widgetType,
      displayValue: bestTarget.displayValue,
      sourceFile: sourceLocation?.file,
      sourceLine: sourceLocation?.line,
      sourceColumn: sourceLocation?.column,
      textStyle: bestTarget.textStyle,
      iconCodePoint: bestTarget.iconCodePoint,
      iconFontFamily: bestTarget.iconFontFamily,
      imageSource: bestTarget.imageSource,
      provenanceMatches: matches,
    );
  }

  _InspectedTarget? _resolveTarget(Element element, RenderBox renderBox) {
    final Rect globalRect = _globalRectFor(renderBox);

    Element? current = element;
    for (int depth = 0; depth < 6 && current != null; depth++) {
      final Widget widget = current.widget;

      if (widget is Icon) {
        final IconData? iconData = widget.icon;
        return _InspectedTarget(
          element: current,
          boundingBox: globalRect,
          widgetType: 'Icon',
          displayValue: widget.semanticLabel,
          iconCodePoint: iconData?.codePoint,
          iconFontFamily: iconData?.fontFamily,
          textStyle: TextStyle(color: widget.color, fontSize: widget.size),
          isSpecialized: true,
        );
      }

      if (widget is Text) {
        final String? text = widget.data ?? widget.textSpan?.toPlainText();
        TextStyle? resolvedStyle = widget.style;
        if (renderBox is RenderParagraph) {
          resolvedStyle = renderBox.text.style ?? resolvedStyle;
        }
        return _InspectedTarget(
          element: current,
          boundingBox: globalRect,
          widgetType: 'Text',
          displayValue: text,
          textStyle: resolvedStyle,
          isSpecialized: true,
        );
      }

      if (widget is Image) {
        return _InspectedTarget(
          element: current,
          boundingBox: globalRect,
          widgetType: 'Image',
          imageSource: _describeImageProvider(widget.image),
          isSpecialized: true,
        );
      }

      Element? parent;
      current.visitAncestorElements((Element ancestor) {
        parent = ancestor;
        return false;
      });
      current = parent;
    }

    if (renderBox is RenderParagraph) {
      return _InspectedTarget(
        element: element,
        boundingBox: globalRect,
        widgetType: element.widget.runtimeType.toString(),
        displayValue: renderBox.text.toPlainText(),
        textStyle: renderBox.text.style,
        isSpecialized: true,
      );
    }

    return _InspectedTarget(
      element: element,
      boundingBox: globalRect,
      widgetType: element.widget.runtimeType.toString(),
      isSpecialized: false,
    );
  }

  _InspectedTarget _resolveRenderBoxFallback(RenderBox renderBox) {
    final Rect globalRect = _globalRectFor(renderBox);
    if (renderBox is RenderParagraph) {
      return _InspectedTarget(
        element: null,
        boundingBox: globalRect,
        widgetType: 'Text',
        displayValue: renderBox.text.toPlainText(),
        textStyle: renderBox.text.style,
        isSpecialized: true,
      );
    }
    if (renderBox is RenderImage) {
      return _InspectedTarget(
        element: null,
        boundingBox: globalRect,
        widgetType: 'Image',
        isSpecialized: true,
      );
    }
    return _InspectedTarget(
      element: null,
      boundingBox: globalRect,
      widgetType: renderBox.runtimeType.toString(),
      isSpecialized: false,
    );
  }

  Rect _globalRectFor(RenderBox renderBox) {
    final Matrix4 transform = renderBox.getTransformTo(null);
    return MatrixUtils.transformRect(transform, Offset.zero & renderBox.size);
  }

  String _describeImageProvider(ImageProvider provider) {
    if (provider is ResizeImage) {
      return _describeImageProvider(provider.imageProvider);
    }
    if (provider is NetworkImage) {
      return provider.url;
    }
    if (provider is AssetImage) {
      return provider.assetName;
    }
    if (provider is ExactAssetImage) {
      return provider.assetName;
    }
    if (provider is FileImage) {
      return provider.file.path;
    }
    if (provider is MemoryImage) {
      return 'MemoryImage (${provider.bytes.length} bytes)';
    }
    return provider.runtimeType.toString();
  }

  _SourceLocation? _extractSourceLocation(Element element) {
    try {
      final DiagnosticsNode node = element.toDiagnosticsNode();
      final Map<String, Object?> json = node.toJsonMap(
        InspectorSerializationDelegate(
          service: WidgetInspectorService.instance,
          includeProperties: false,
          subtreeDepth: 0,
        ),
      );
      final Object? location = json['creationLocation'];
      if (location is Map<Object?, Object?>) {
        final String? rawFile = location['file']?.toString();
        final int? line = location['line'] as int?;
        final int? column = location['column'] as int?;
        if (rawFile != null && rawFile.isNotEmpty) {
          return _SourceLocation(
            file: _shortenFilePath(rawFile),
            line: line,
            column: column,
          );
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  String _shortenFilePath(String path) {
    final int libIndex = path.lastIndexOf('/lib/');
    if (libIndex != -1) {
      return path.substring(libIndex + 1);
    }
    final int lastSlash = path.lastIndexOf('/');
    if (lastSlash != -1 && lastSlash + 1 < path.length) {
      return path.substring(lastSlash + 1);
    }
    return path;
  }
}

class _InspectedTarget {
  const _InspectedTarget({
    required this.element,
    required this.boundingBox,
    required this.widgetType,
    required this.isSpecialized,
    this.displayValue,
    this.textStyle,
    this.iconCodePoint,
    this.iconFontFamily,
    this.imageSource,
  });

  final Element? element;
  final Rect boundingBox;
  final String widgetType;
  final bool isSpecialized;
  final String? displayValue;
  final TextStyle? textStyle;
  final int? iconCodePoint;
  final String? iconFontFamily;
  final String? imageSource;
}

class _SourceLocation {
  const _SourceLocation({
    required this.file,
    this.line,
    this.column,
  });

  final String file;
  final int? line;
  final int? column;
}
