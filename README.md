<div align="center">

# ui_xray

**Zero-touch runtime UI & backend API provenance inspector for Flutter.**

Hover on Web/Desktop or tap on Mobile to trace any rendered `Text`, `Icon`, `Image`, or widget straight back to its **HTTP endpoint**, **latency**, **JSON key path**, and **Dart source file & line** — without wrapping or modifying a single widget or model.

[![pub package](https://img.shields.io/pub/v/ui_xray.svg)](https://pub.dev/packages/ui_xray)
[![license](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-%3E%3D3.10.0-02569B?logo=flutter)](https://flutter.dev)
[![Release Safe](https://img.shields.io/badge/release%20overhead-0%25%20(kDebugMode)-10B981)](#release-build-safety)

</div>

---

## Why `ui_xray`?

In real-world apps, answering *"Where does this number on screen come from?"* usually means grepping through view models, repositories, and Swagger docs. `ui_xray` connects the dots at runtime:

```text
┌──────────────────────────────────────────────────────────┐
│ [Text]  lib/screens/customer_screen.dart:142         [✕] │
├──────────────────────────────────────────────────────────┤
│ GET  200  84ms                                  14:32:09 │
│ https://api.acme.dev/v1/customers/42                     │
│ KEY  data.customer.lifetimeSpend                         │
│ ▾ Other matches (1)                                      │
├──────────────────────────────────────────────────────────┤
│ Value   $1,249.00                                        │
│ Style   Inter · 16.0px · w600                            │
│ Color   ■ #FF0F172A                                      │
├──────────────────────────────────────────────────────────┤
│ [Copy Key Path] [Copy Endpoint] [Copy cURL] [Copy Source]│
└──────────────────────────────────────────────────────────┘
```

## Features

- **Zero-Touch Integration** — Plug in `XrayDioInterceptor` (or `recordRawJsonResponse` for any HTTP client), `XrayNavigatorObserver`, and `XrayOverlay`. No changes to existing widgets, screens, or models.
- **Backend API Provenance** — Automatically flattens JSON payloads and maps rendered strings and image URLs back to the exact HTTP method, endpoint, status code, response latency (`ms`), timestamp, and JSON key path (e.g. `data.items[0].title`).
- **Route-Aware & Recency Ranking** — Prioritizes responses fetched on the active route so common values like `"Active"` or `"0"` resolve to the right endpoint.
- **Alternate Matches** — Expand **Other matches (N)** right inside the card when a value appears across multiple API responses.
- **~Partial Match Fallback** — Normalized and substring matching for formatted currencies (`$1,249.00` ↔ `1249.00`), dates, and phone numbers.
- **UI & Source Metadata** — Shows widget type, Dart source file & line number, `TextStyle` (font family, size, weight, color swatch), `IconData` (`codePoint` & `fontFamily`), and `Image` source.
- **One-Click Developer Actions** — Copy JSON key path, full endpoint URL, `cURL` command, `file:line` source location, or raw value directly to the clipboard.
- **Keyboard Shortcuts (Web & Desktop)** — Press `Alt + X` to toggle X-Ray mode and `Escape` to unpin or exit.
- **Auto-Disabled in Release** — Short-circuits via `kDebugMode` so release builds compile to a passthrough with zero overhead.

---

## Installation

```yaml
dependencies:
  ui_xray: ^0.1.0
  dio: ^5.0.0 # Optional if you use XrayDioInterceptor
```

---

## Quick Setup

### 1. Index API Responses

**With Dio (recommended):**

```dart
final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'));
dio.interceptors.add(XrayDioInterceptor());
```

**With `package:http`, `HttpClient`, or GraphQL:**

```dart
final stopwatch = Stopwatch()..start();
final response = await http.get(Uri.parse('https://api.example.com/v1/user'));
stopwatch.stop();

ProvenanceRegistry.instance.recordRawJsonResponse(
  method: 'GET',
  url: response.request!.url,
  statusCode: response.statusCode,
  durationMs: stopwatch.elapsedMilliseconds,
  body: response.body,
);
```

### 2. Wrap Your App with `XrayOverlay` & `XrayNavigatorObserver`

```dart
MaterialApp(
  navigatorObservers: [
    XrayNavigatorObserver(),
  ],
  builder: (context, child) {
    return XrayOverlay(
      child: child ?? const SizedBox.shrink(),
    );
  },
  home: const HomeScreen(),
);
```

> **Tip (GoRouter / nested navigators):** Pass `XrayNavigatorObserver()` to your router's `observers` list as well so route-aware ranking stays accurate across nested routes.

---

## Usage & Controls

| Platform | Toggle X-Ray | Preview Widget | Pin / Unpin Card |
| :--- | :--- | :--- | :--- |
| **Web / Desktop** | Click **X-Ray** pill or `Alt + X` | Hover over any widget | Click widget (or `Escape` to close) |
| **iOS / Android** | Tap **X-Ray** pill | — | Tap or long-press any widget |

---

## Customization

### `XrayOverlay`

| Parameter | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `enabled` | `bool` | `true` | Master switch (always disabled in release builds). |
| `controller` | `XrayController?` | `null` | Pass your own controller to toggle or clear programmatically. |
| `registry` | `ProvenanceRegistry?` | `null` | Custom registry instance (defaults to `ProvenanceRegistry.instance`). |
| `showToggleButton` | `bool` | `true` | Show or hide the floating **X-Ray** pill button. |
| `toggleAlignment` | `Alignment` | `Alignment.bottomRight` | Position of the floating toggle button. |
| `enableKeyboardShortcuts` | `bool` | `true` | Enable `Alt + X` toggle and `Escape` dismiss on Web/Desktop. |
| `onInspect` | `ValueChanged<WidgetInspectionResult?>?` | `null` | Callback invoked whenever a widget is inspected. |

### Programmatic Control

```dart
final xrayController = XrayController();

// Toggle from your own debug menu or dev drawer:
xrayController.toggle();
```

---

## Release Build Safety

All inspection, hit-testing, keyboard listeners, and JSON indexing are guarded by `kDebugMode`. In `profile` and `release` builds:

- `XrayOverlay` immediately returns `widget.child` with no `Stack`, `MouseRegion`, or `GestureDetector` overhead.
- `XrayDioInterceptor` forwards requests/responses untouched.
- `ProvenanceRegistry` ignores writes and returns empty results.

---

## Running the Example

```bash
cd example
flutter pub get
flutter run -d chrome
```

---

## License

MIT — see [LICENSE](LICENSE) for details.
