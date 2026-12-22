<p align="center">
  <img src=".github/assets/banner.svg" alt="Follower Reports: compare followers and following on your device" width="100%">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/Backend-none-DB2777?style=flat-square" alt="Backend none">
  <img src="https://img.shields.io/badge/Status-proof_of_concept-6B7280?style=flat-square" alt="Status proof of concept">
</p>

<p align="center">
  <a href="#preview">Screens</a> ·
  <a href="#features">Features</a> ·
  <a href="#getting-started">Getting started</a> ·
  <a href="docs/implementation-notes.md">Implementation notes</a>
</p>

<p align="center">
  <img src="https://skillicons.dev/icons?i=flutter,dart" alt="Built with flutter, dart">
</p>

**Follower Reports** is a mobile Flutter proof of concept for comparing Instagram
followers and following on your device. It uses a WebView login, local snapshots and
on-device relationship calculations, with no app backend.

> [!WARNING]
> This project uses undocumented Instagram web endpoints. They can change without
> notice, trigger challenges or rate limits, and may conflict with platform terms.
> See the [API limitations](docs/implementation-notes.md#api-limitations).

<a id="preview"></a>

## 📊 Explore a follower report

A sample account shows how the same two lists produce different reports. All names and counts are fictional.

<table>
  <tr>
    <td align="center" width="25%"><a href=".github/assets/dashboard.png"><img src=".github/assets/dashboard.png" alt="Overview" width="212"></a></td>
    <td align="center" width="25%"><a href=".github/assets/people.png"><img src=".github/assets/people.png" alt="Followers" width="212"></a></td>
    <td align="center" width="25%"><a href=".github/assets/compare.png"><img src=".github/assets/compare.png" alt="Not following back" width="212"></a></td>
    <td align="center" width="25%"><a href=".github/assets/settings.png"><img src=".github/assets/settings.png" alt="History controls" width="212"></a></td>
  </tr>
  <tr>
    <td align="center"><sub><b>Overview</b></sub></td>
    <td align="center"><sub><b>Followers</b></sub></td>
    <td align="center"><sub><b>Not following back</b></sub></td>
    <td align="center"><sub><b>History controls</b></sub></td>
  </tr>
</table>

<a id="features"></a>

## ✨ Features

| Area | Behavior |
| --- | --- |
| 🔐 **Sign in** | Instagram's own login page inside a WebView |
| 👥 **Compare** | Followers, following, mutuals, fans and accounts not following back |
| 🧮 **Calculate** | Compare user IDs locally rather than matching usernames |
| 💾 **Snapshots** | Keep the previous valid snapshot if a sync fails partway through |
| 📄 **Pagination** | Follow returned cursors with a configurable development guard |
| 🛡️ **Session storage** | Keep session values in secure storage; redact sensitive log values |

## 🧭 How it works

```mermaid
flowchart LR
  A["WebView login"] --> B["Secure session storage"]
  B --> C["Fetch both lists"]
  C --> D["Local snapshot"]
  D --> E["Compare relationships"]
```

Session values use `flutter_secure_storage`. Report snapshots use regular local JSON
storage; see [what is stored where](docs/implementation-notes.md#local-storage).

<a id="getting-started"></a>

## 🚀 Getting started

Use a Flutter SDK matching [`pubspec.yaml`](pubspec.yaml) and an Android or iOS device.
iOS builds require macOS with Xcode.

```sh
flutter pub get
flutter run -d <device-id>
```

Real account login can require challenges or two-factor verification. WebView cookie
behavior varies by platform; a completed login does not guarantee the remote endpoints
will accept the session.

## ✅ Tests

```sh
flutter analyze
flutter test
```

Tests use mocked or fake responses and do not require a real Instagram account. They
cover relationship calculations, pagination, errors, redaction and local persistence.

## 📚 Documentation

[Implementation notes](docs/implementation-notes.md) ·
[Instagram client behavior](docs/implementation-notes.md#instagram-client) ·
[WebView limitations](docs/implementation-notes.md#webview-limitations) ·
[Security notes](docs/implementation-notes.md#security)
