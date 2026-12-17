# Changelog

All notable changes to `ui_xray` will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.1] - 2026-12-17

### Added
- **Opt-In Release & Profile Mode (`allowInRelease`)**: Added `allowInRelease` (default `false`) to `XrayOverlay`, `XrayController`, `XrayDioInterceptor`, `XrayNavigatorObserver`, `XrayWidgetInspector`, and `ProvenanceRegistry`, plus a `RenderBox` fallback inspector when `debugCreator` is stripped in release AOT builds.

### Fixed
- **Scrolling in X-Ray Mode**: Removed `AbsorbPointer` blocking and switched tap inspection to `onTapUp` with `ScrollNotification` handling so touch drags and mouse-wheel scrolling work normally while X-Ray is active.
- **Flutter 3.47+ Compatibility (160/160 pub points)**: Replaced `package:flutter/material.dart` imports in all library widgets with `package:flutter/widgets.dart`, removing all `deprecated_member_use` analyzer infos and making `ui_xray` compatible with `MaterialApp`, `CupertinoApp`, and `WidgetsApp`.

## [1.0.1] - 2026-12-17

### Added
- **Opt-In Release & Profile Mode (`allowInRelease`)**: Added `allowInRelease` (default `false`) to `XrayOverlay`, `XrayController`, `XrayDioInterceptor`, `XrayNavigatorObserver`, `XrayWidgetInspector`, and `ProvenanceRegistry`, plus a `RenderBox` fallback inspector when `debugCreator` is stripped in release AOT builds.

### Fixed
- **Flutter 3.47+ Compatibility (160/160 pub points)**: Replaced `package:flutter/material.dart` imports in all library widgets with `package:flutter/widgets.dart`, removing all `deprecated_member_use` analyzer infos and making `ui_xray` compatible with `MaterialApp`, `CupertinoApp`, and `WidgetsApp`.

## [1.0.0] - 2026-12-16

### Added
- **Zero-Touch API Provenance (`ProvenanceRegistry` & `XrayDioInterceptor`)**:
  - Automatic recursive JSON flattening into dot/bracket key paths (`data.items[0].title`).
  - Route-aware and recency-based ranking via `XrayNavigatorObserver`.
  - Normalized & substring partial matching for formatted currencies, dates, and phone numbers.
  - Request latency tracking (`durationMs`) displayed in the inspector card.
  - `ProvenanceRegistry.recordRawJsonResponse` helper for `package:http`, `HttpClient`, and custom clients.
- **Runtime UI Inspector (`XrayOverlay`, `XrayWidgetInspector`, `XrayInspectorCard`)**:
  - Hover inspection on Flutter Web/Desktop and tap/long-press inspection on Mobile.
  - Live bounding box overlay (`XrayBoundingBox`) with widget type and dimensions.
  - Source file & line location extraction (`file:line`), `TextStyle` + color swatch, `IconData`, and `Image` source metadata.
  - Expandable **Other matches (N)** view when a value maps to multiple endpoints.
  - One-click clipboard actions: **Copy Key Path**, **Copy Endpoint**, **Copy cURL**, **Copy Source**, and **Copy Value**.
  - Keyboard shortcuts (`Alt + X` to toggle, `Escape` to clear/exit) and `onInspect` callback.
  - Programmatic control via `XrayController`.
- **Release-Mode Safety & Opt-In**: All overlay, interceptor, and registry operations short-circuit when `!kDebugMode` by default, with an explicit `allowInRelease: true` opt-in (including `RenderBox` fallback inspection) for staging/QA release builds.
