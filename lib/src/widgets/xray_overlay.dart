import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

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
    this.allowInRelease = false,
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

  /// Allows the X-Ray overlay to run in profile and release builds (for
  /// internal QA or staging apps).
  ///
  /// Defaults to `false` so production builds incur zero overhead. Note that
  /// Dart `file:line` source locations are stripped by Flutter in release AOT
  /// builds.
  final bool allowInRelease;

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

  bool get _isEnabled =>
      widget.enabled && (kDebugMode || widget.allowInRelease);

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ??
        XrayController(allowInRelease: widget.allowInRelease);
    _inspector = XrayWidgetInspector(
      registry: widget.registry,
      allowInRelease: widget.allowInRelease,
    );
    _syncKeyboardHandler();
  }

  @override
  void didUpdateWidget(covariant XrayOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller ||
        (widget.controller == null &&
            widget.allowInRelease != oldWidget.allowInRelease)) {
      if (_ownsController) {
        _controller.dispose();
      }
      _ownsController = widget.controller == null;
      _controller = widget.controller ??
          XrayController(allowInRelease: widget.allowInRelease);
    }
    if (widget.registry != oldWidget.registry ||
        widget.allowInRelease != oldWidget.allowInRelease) {
      _inspector = XrayWidgetInspector(
        registry: widget.registry,
        allowInRelease: widget.allowInRelease,
      );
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
    final bool shouldListen = _isEnabled && widget.enableKeyboardShortcuts;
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
    if (!_isEnabled) {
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
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (ScrollNotification notification) {
                        if (active &&
                            notification is ScrollStartNotification &&
                            _controller.selectedResult != null &&
                            !_controller.isPinned) {
                          _controller.clearSelection();
                        }
                        return false;
                      },
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTapUp: active
                            ? (TapUpDetails details) =>
                                _inspectAt(details.globalPosition, pin: true)
                            : null,
                        onLongPressStart: active
                            ? (LongPressStartDetails details) =>
                                _inspectAt(details.globalPosition, pin: true)
                            : null,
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
