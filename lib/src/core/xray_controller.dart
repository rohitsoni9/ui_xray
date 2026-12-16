import 'package:flutter/foundation.dart';

import 'xray_models.dart';

/// Controls the runtime state of [XrayOverlay].
class XrayController extends ChangeNotifier {
  XrayController({bool initialActive = false}) : _isActive = initialActive;

  bool _isActive;
  WidgetInspectionResult? _selectedResult;
  bool _isPinned = false;

  bool get isActive => _isActive;
  WidgetInspectionResult? get selectedResult => _selectedResult;
  bool get isPinned => _isPinned;

  void toggle() {
    if (!kDebugMode) {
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
    if (!kDebugMode || _isActive == value) {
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
    if (!kDebugMode) {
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
