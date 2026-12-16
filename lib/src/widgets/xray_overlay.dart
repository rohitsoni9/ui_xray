import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/provenance_registry.dart';
import '../core/xray_controller.dart';
import '../core/xray_models.dart';
import '../inspection/xray_widget_inspector.dart';
import 'xray_bounding_box.dart';
import 'xray_inspector_card.dart';
import 'xray_toggle_button.dart';

/// Root wrapper widget that enables zero-touch hover and tap UI inspection
/// in debug builds and compiles to a no-op passthrough in release builds.
class XrayOverlay extends StatefulWidget {
  const XrayOverlay({
    super.key,
    required this.child,
    this.enabled = true,
    this.controller,
    this.registry,
    this.showToggleButton = true,
    this.toggleAlignment = Alignment.bottomRight,
    this.enableKeyboardShortcuts = true,
    this.onInspect,
  });

  final Widget child;
  final bool enabled;
  final XrayController? controller;
  final ProvenanceRegistry? registry;
  final bool showToggleButton;
  final Alignment toggleAlignment;

  /// Enables `Alt + X` to toggle X-Ray mode and `Escape` to clear/exit on
  /// Web and Desktop in debug builds.
  final bool enableKeyboardShortcuts;

  /// Optional callback invoked whenever a widget is inspected.
  final ValueChanged<WidgetInspectionResult?>? onInspect;

  @override
  State<XrayOverlay> createState() => _XrayOverlayState();
}

class _XrayOverlayState extends State<XrayOverlay> {
  final GlobalKey _childKey = GlobalKey();
  late XrayController _controller;
  late bool _ownsController;
  late XrayWidgetInspector _inspector;
  DateTime _lastHoverTime = DateTime.fromMillisecondsSinceEpoch(0);

  bool _keyboardHandlerRegistered = false;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? XrayController();
    _inspector = XrayWidgetInspector(registry: widget.registry);
    _syncKeyboardHandler();
  }

  @override
  void didUpdateWidget(covariant XrayOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      if (_ownsController) {
        _controller.dispose();
      }
      _ownsController = widget.controller == null;
      _controller = widget.controller ?? XrayController();
    }
    if (widget.registry != oldWidget.registry) {
      _inspector = XrayWidgetInspector(registry: widget.registry);
    }
    _syncKeyboardHandler();
  }

  @override
  void dispose() {
    if (_keyboardHandlerRegistered) {
      HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
      _keyboardHandlerRegistered = false;
    }
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _syncKeyboardHandler() {
    final bool shouldListen =
        kDebugMode && widget.enabled && widget.enableKeyboardShortcuts;
    if (shouldListen && !_keyboardHandlerRegistered) {
      HardwareKeyboard.instance.addHandler(_handleKeyEvent);
      _keyboardHandlerRegistered = true;
    } else if (!shouldListen && _keyboardHandlerRegistered) {
      HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
      _keyboardHandlerRegistered = false;
    }
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) {
      return false;
    }
    if (event.logicalKey == LogicalKeyboardKey.keyX &&
        HardwareKeyboard.instance.isAltPressed) {
      _controller.toggle();
      return true;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape && _controller.isActive) {
      if (_controller.isPinned || _controller.selectedResult != null) {
        _controller.clearSelection();
      } else {
        _controller.setActive(false);
      }
      return true;
    }
    return false;
  }

  void _inspectAt(Offset globalPosition, {required bool pin}) {
    final WidgetInspectionResult? result = _inspector.inspectAt(
      rootKey: _childKey,
      globalPosition: globalPosition,
    );
    _controller.select(result, pinned: pin);
    widget.onInspect?.call(result);
  }

  void _onHover(PointerEvent event) {
    if (_controller.isPinned) {
      return;
    }
    final DateTime now = DateTime.now();
    if (now.difference(_lastHoverTime).inMilliseconds < 40) {
      return;
    }
    _lastHoverTime = now;
    _inspectAt(event.position, pin: false);
  }

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode || !widget.enabled) {
      return widget.child;
    }

    return ListenableBuilder(
      listenable: _controller,
      builder: (BuildContext context, Widget? _) {
        final bool active = _controller.isActive;
        final WidgetInspectionResult? selected = _controller.selectedResult;

        return Directionality(
          textDirection: TextDirection.ltr,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final Size viewportSize = constraints.biggest;
              return Stack(
                fit: StackFit.passthrough,
                children: <Widget>[
                  MouseRegion(
                    opaque: false,
                    onHover: active ? _onHover : null,
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTapDown: active
                          ? (TapDownDetails details) =>
                              _inspectAt(details.globalPosition, pin: true)
                          : null,
                      onLongPressStart: active
                          ? (LongPressStartDetails details) =>
                              _inspectAt(details.globalPosition, pin: true)
                          : null,
                      child: AbsorbPointer(
                        absorbing: active,
                        child: KeyedSubtree(
                          key: _childKey,
                          child: widget.child,
                        ),
                      ),
                    ),
                  ),
                  if (active && selected != null)
                    XrayBoundingBox(
                      rect: selected.boundingBox,
                      widgetType: selected.widgetType,
                      hasProvenance: selected.provenanceMatches.isNotEmpty,
                    ),
                  if (active && selected != null)
                    XrayInspectorCard(
                      result: selected,
                      viewportSize: viewportSize,
                      isPinned: _controller.isPinned,
                      onClose: _controller.clearSelection,
                    ),
                  if (widget.showToggleButton)
                    Align(
                      alignment: widget.toggleAlignment,
                      child: SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: XrayToggleButton(
                            isActive: active,
                            onToggle: _controller.toggle,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}
