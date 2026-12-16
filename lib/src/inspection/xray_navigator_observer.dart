import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../core/provenance_registry.dart';

/// Tracks active navigation routes so [ProvenanceRegistry] can prioritize API
/// responses fetched on the current screen.
class XrayNavigatorObserver extends NavigatorObserver {
  XrayNavigatorObserver({
    ProvenanceRegistry? registry,
    this.enabled = true,
  }) : _registry = registry ?? ProvenanceRegistry.instance;

  final ProvenanceRegistry _registry;
  final bool enabled;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _updateRoute(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _updateRoute(previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _updateRoute(newRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    _updateRoute(previousRoute);
  }

  void _updateRoute(Route<dynamic>? route) {
    if (!kDebugMode || !enabled) {
      return;
    }
    final String? name = route?.settings.name;
    if (name != null && name.isNotEmpty) {
      _registry.currentRoute = name;
    }
  }
}
