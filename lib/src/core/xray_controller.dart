import 'package:flutter/foundation.dart';

import 'xray_models.dart';

/// Controls the runtime state of [XrayOverlay].
class XrayController extends ChangeNotifier {
  XrayController({
    bool initialActive = false,
    this.allowInRelease = false,
  }) : _isActive = initialActive;

  /// Allows controlling [XrayOverlay] in profile and release builds.
  final bool allowInRelease;

  bool _isActive;
  WidgetInspectionResult? _selectedResult;
  bool _isPinned = false;

  bool get _isEnabled => kDebugMode || allowInRelease;
  bool get isActive => _isActive;
  WidgetInspectionResult? get selectedResult => _selectedResult;
  bool get isPinned => _isPinned;

  void toggle() {
    if (!_isEnabled) {
      return;
    }
    _isActive = !_isActive;
    if (!_isActive) {
      _selectedResult = null;
      _isPinned = false;
    }
    notifyListeners();
  }

  void setActive(bool value) {
    if (!_isEnabled || _isActive == value) {
      return;
    }
    _isActive = value;
    if (!_isActive) {
      _selectedResult = null;
      _isPinned = false;
    }
    notifyListeners();
  }

  void select(WidgetInspectionResult? result, {bool pinned = false}) {
    if (!_isEnabled) {
      return;
    }
    _selectedResult = result;
    _isPinned = pinned && result != null;
    notifyListeners();
  }

  void clearSelection() {
    if (_selectedResult == null && !_isPinned) {
      return;
    }
    _selectedResult = null;
    _isPinned = false;
    notifyListeners();
  }
}
