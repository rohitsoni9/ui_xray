<div align="center">

<img src="https://raw.githubusercontent.com/rohitsoni9/ui_xray/main/assets/banner.svg" alt="ui_xray — Zero-touch runtime UI and API provenance inspector for Flutter" width="100%" />

<br />
<br />

[![pub package](https://img.shields.io/pub/v/ui_xray?style=for-the-badge&logo=dart&logoColor=white&color=02569B)](https://pub.dev/packages/ui_xray)
[![pub points](https://img.shields.io/pub/points/ui_xray?style=for-the-badge&color=10B981)](https://pub.dev/packages/ui_xray/score)
[![license](https://img.shields.io/badge/license-MIT-38BDF8?style=for-the-badge)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-%3E%3D3.10.0-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev)
[![Release Overhead](https://img.shields.io/badge/Release%20Overhead-0%25%20(kDebugMode)-059669?style=for-the-badge)](#release-build-safety)

<br />

**Stop grepping view models and Swagger docs just to find where a value on screen came from.**  
Hover on **Web / Desktop** or tap on **Mobile** to trace any rendered `Text`, `Icon`, `Image`, or widget straight back to its **HTTP endpoint**, **latency**, **JSON key path**, and **Dart source file & line** — with **zero changes** to your existing widgets or models.

<br />

<img src="https://raw.githubusercontent.com/rohitsoni9/ui_xray/main/assets/demo.svg" alt="ui_xray live inspection preview" width="100%" />

</div>

---

## ✨ Highlights

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>🔌 Zero-Touch Integration</h3>
      Plug in <code>XrayDioInterceptor</code> (or <code>recordRawJsonResponse</code> for any HTTP client), <code>XrayNavigatorObserver</code>, and <code>XrayOverlay</code>. Never wrap or modify your widgets or models.
    </td>
    <td width="50%" valign="top">
      <h3>🛰️ Live API Provenance</h3>
      Automatically flattens JSON responses and maps UI strings &amp; image URLs back to the exact <b>HTTP method</b>, <b>URL</b>, <b>status code</b>, <b>latency (ms)</b>, and <b>JSON key path</b>.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🧭 Route-Aware &amp; Multi-Match</h3>
      Prioritizes endpoints fetched on the active route so common values like <code>"Active"</code> resolve accurately, with an expandable <b>Other matches (N)</b> list.
    </td>
    <td width="50%" valign="top">
      <h3>⚡ One-Click Dev Actions</h3>
      Copy the <b>JSON Key Path</b>, <b>Endpoint URL</b>, ready-to-run <b>cURL</b> command, <b>file:line</b> source location, or raw value in a single click.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🎨 UI &amp; Source Metadata</h3>
      Inspect widget type, dimensions, Dart <code>file:line</code>, <code>TextStyle</code> + color swatch, <code>IconData</code> codePoint, and <code>Image</code> source.
    </td>
    <td width="50%" valign="top">
      <h3>🛡️ 0% Release Overhead</h3>
      All hit-testing, listeners, and JSON indexing short-circuit via <code>kDebugMode</code>. Release &amp; profile builds compile to a clean passthrough.
    </td>
  </tr>
</table>

---

## 📦 Installation

```yaml
dependencies:
  ui_xray: ^1.0.3
  dio: ^5.0.0 # Optional if you use XrayDioInterceptor
```

---

## 🚀 Quick Setup (60 Seconds)

### 1. Index API Responses

**With Dio:**

```dart
final dio = Dio(BaseOptions(baseUrl: 'https://api.example.com'));
dio.interceptors.add(XrayDioInterceptor());
```

<details>
<summary><b>Using <code>package:http</code>, <code>HttpClient</code>, or GraphQL?</b> (1-line helper)</summary>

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

</details>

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

> **GoRouter / Nested Navigators:** Pass `XrayNavigatorObserver()` to your router's `observers` list too so route-aware ranking stays accurate across nested routes.

---

## 🎮 Controls & Shortcuts

| Platform | Toggle X-Ray | Preview Widget | Pin / Dismiss Card |
| :--- | :--- | :--- | :--- |
| **Web / Desktop** | Click **X-Ray** pill or press `Alt + X` | Hover over any widget | Click widget (or press `Escape` to close) |
| **iOS / Android** | Tap **X-Ray** pill | — | Tap or long-press any widget |

---

## ⚙️ Configuration

### `XrayOverlay`

| Parameter | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `enabled` | `bool` | `true` | Master switch (always disabled in release builds). |
| `controller` | `XrayController?` | `null` | Pass your own controller to toggle or clear programmatically. |
| `registry` | `ProvenanceRegistry?` | `null` | Custom registry instance (defaults to `ProvenanceRegistry.instance`). |
| `showToggleButton` | `bool` | `true` | Show or hide the floating **X-Ray** pill button. |
| `toggleAlignment` | `Alignment` | `Alignment.bottomRight` | Position of the floating toggle button. |
| `enableKeyboardShortcuts` | `bool` | `true` | Enable `Alt + X` toggle and `Escape` dismiss on Web/Desktop. |
| `allowInRelease` | `bool` | `false` | Opt-in to run in profile/release builds (e.g. QA/staging). |
| `onInspect` | `ValueChanged<WidgetInspectionResult?>?` | `null` | Callback invoked whenever a widget is inspected. |

<details>
<summary><b>Programmatic Control with <code>XrayController</code></b></summary>

```dart
final xrayController = XrayController();

// Toggle from your own debug menu or dev drawer:
xrayController.toggle();

// Clear current selection:
xrayController.clearSelection();
```

</details>

---

## 🛡️ Release Build Safety (and QA Opt-In)

By default, all inspection, hit-testing, keyboard listeners, and JSON indexing are guarded by `kDebugMode`:

- `XrayOverlay` immediately returns `widget.child` with no `Stack`, `MouseRegion`, or `GestureDetector` overhead.
- `XrayDioInterceptor` forwards requests and responses untouched.
- `ProvenanceRegistry` ignores writes and returns empty results.

<details>
<summary><b>Enabling <code>ui_xray</code> in Staging / QA Release Builds</b></summary>

Pass `allowInRelease: true` when you explicitly want testers to inspect a release or profile build (note: Dart `file:line` source locations are stripped by Flutter's release AOT compiler):

```dart
final xrayRegistry = ProvenanceRegistry(allowInRelease: true);

final dio = Dio()
  ..interceptors.add(
    XrayDioInterceptor(registry: xrayRegistry, allowInRelease: true),
  );

MaterialApp(
  navigatorObservers: [
    XrayNavigatorObserver(registry: xrayRegistry, allowInRelease: true),
  ],
  builder: (context, child) => XrayOverlay(
    registry: xrayRegistry,
    allowInRelease: true,
    child: child ?? const SizedBox.shrink(),
  ),
);
```

</details>

---

## 🧪 Running the Example

```bash
cd example
flutter pub get
flutter run -d chrome
```

---

## 📄 License

MIT — see [LICENSE](https://github.com/rohitsoni9/ui_xray/blob/main/LICENSE) for details.
