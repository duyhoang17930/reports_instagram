<p align="center">
  <img src=".github/assets/banner.svg" alt="Follower Reports: compare followers and following on your device" width="100%">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/Backend-none-DB2777?style=flat-square" alt="Backend none">
  <img src="https://img.shields.io/badge/Status-proof_of_concept-6B7280?style=flat-square" alt="Status proof of concept">
</p>

<p align="center">
  <img src="https://skillicons.dev/icons?i=flutter,dart" alt="Built with flutter, dart">
</p>

> [!WARNING]
> This proof of concept uses undocumented Instagram endpoints. They can break at any time, trigger rate limits or go
> against Instagram's terms. Read the [limitation](#%EF%B8%8F-important-limitation) before using it.

Follower Reports is a mobile-only Flutter proof of concept for comparing Instagram Followers and Following locally on the device.

It does **not** use any backend, server, cloud database, scheduled worker, web dashboard, analytics pipeline, or remote notification service.

## 📱 Mobile-only flow

Everything runs on the phone:

```mermaid
flowchart LR
  A["Instagram login<br/>in a WebView"] --> B["Session cookies<br/>secure storage"]
  B --> C["Fetch followers<br/>and following"]
  C --> D["Local snapshot"]
  D --> E["Mutual, fans,<br/>not following back"]
```

The app opens Instagram’s real web login page inside a WebView:

- `https://www.instagram.com/accounts/login/`

The user enters credentials directly on Instagram’s page. The app does not provide a custom username/password form.

## 🔐 Secure vs non-secure local storage

### Stored securely

Sensitive Instagram session values are stored with `flutter_secure_storage`, which maps to Keychain on iOS and encrypted device storage on Android.

This includes the captured cookie/session bundle such as:

- `sessionid`
- `csrftoken`
- `ds_user_id`
- any other stored Instagram cookies required for the authenticated session

These values are **not** stored in plain local JSON files.

### Stored in regular local app storage

Non-sensitive snapshot/report data is stored locally in a JSON snapshot file via `path_provider`.

This includes:

- normalized Followers users
- normalized Following users
- snapshot creation time
- locally calculated relationship categories

## 🌐 Instagram client behavior

All Instagram HTTP logic is isolated in `InstagramClient`.

It is responsible for:

- loading stored cookies
- building the `Cookie` header
- deriving `X-CSRFToken` from `csrftoken`
- using the authenticated `ds_user_id`
- validating the session
- fetching followers and following pages
- parsing JSON
- handling expired sessions, rate limits, malformed payloads, and schema changes
- updating stored cookies when response headers provide replacements

## 📄 Pagination

The app does **not** assume page numbers by adding 12 manually.

It follows Instagram’s returned cursor values, such as:

- `next_max_id`
- `next_max_id_v2`
- fallback cursor fields when available

Sync stops when:

- the response says there are no more pages, or
- a configurable development guard is reached (`MAX_PAGES_PER_SYNC`)

If pagination fails partway through, the app keeps the previous valid local snapshot instead of overwriting it with partial data.

## 🧮 Local relationship calculations

After Followers and Following are fetched, the app calculates locally:

- Followers
- Following
- Mutual
- Not following back
- Fans

Definitions:

- Mutual = `followers ∩ following`
- Not following back = `following - followers`
- Fans = `followers - following`

Comparisons use Instagram user IDs, not usernames.

## ✅ Testing with mocked data

The automated test suite uses mocked or fake local/test responses only.

It does **not** require a real Instagram account.

Current tests cover:

- relationship user normalization
- pagination cursor extraction
- deduplication by Instagram user ID
- Mutual / Not following back / Fans calculations
- expired-session handling
- rate-limit handling
- malformed JSON and unexpected HTML responses
- sensitive value redaction
- local snapshot persistence

Run the checks with:

```bash
flutter analyze
flutter test
```

## 🍪 Known WebView and cookie limitations

### iOS

- Cookie availability depends on the underlying `WKWebView` state.
- Login challenges, checkpoints, or incomplete 2FA can prevent a reusable authenticated cookie set from being captured.
- WebView behavior can vary slightly between simulator and physical device.

### Android

- Cookie persistence depends on the embedded WebView implementation available on the device.
- Account challenge screens and multi-step verification can interrupt the login flow before the session becomes reusable.
- Different Android System WebView versions may behave differently when cookies are updated during navigation.

## 🛡️ Security notes

The app intentionally avoids logging raw sensitive values.

It redacts:

- `sessionid`
- `csrftoken`
- full `Cookie` headers
- `X-IG-WWW-Claim`
- `X-Web-Session-ID`
- passwords

## ⚠️ Important limitation

This proof of concept uses **undocumented Instagram private web endpoints**. Those endpoints may:

- change without notice
- stop working at any time
- return different response schemas
- trigger authentication challenges or rate limits
- violate Instagram platform rules or terms depending on how they are used

Use this project only with that limitation in mind.
