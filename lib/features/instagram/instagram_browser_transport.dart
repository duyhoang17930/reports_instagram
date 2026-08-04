import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../core/errors/app_exception.dart';
import '../../core/logging/redactor.dart';
import 'instagram_client.dart';
import 'instagram_config.dart';
import 'instagram_models.dart';

const String instagramBaseUrl = 'https://www.instagram.com/';
const String instagramLoginUrl = 'https://www.instagram.com/accounts/login/';

class InstagramBrowserTransport {
  InstagramBrowserTransport({
    CookieManager? cookieManager,
    InstagramClientConfig config = const InstagramClientConfig(),
  }) : _cookieManager = cookieManager ?? CookieManager.instance(),
       _config = config;

  final CookieManager _cookieManager;
  final InstagramClientConfig _config;
  final Completer<InAppWebViewController> _controllerCompleter =
      Completer<InAppWebViewController>();

  Completer<void>? _pendingLoadStopCompleter;
  bool _hasLoadedInstagram = false;
  Map<String, String> _formTokens = {};

  /// Gets the stored form tokens (fb_dtsg, jazoest, lsd)
  Map<String, String> get formTokens => _formTokens;

  Future<void> ensureReadyForSession(InstagramSession session) async {
    final controller = await _requireController();
    final existingCookies = await InstagramWebViewBridge.readCookieSnapshot(
      cookieManager: _cookieManager,
      controller: controller,
    );

    if (!existingCookies.matchesRequiredCookies(session)) {
      await InstagramWebViewBridge.clearBrowserState(
        cookieManager: _cookieManager,
      );
      await InstagramWebViewBridge.restoreSessionCookies(
        cookieManager: _cookieManager,
        controller: controller,
        session: session,
      );
    }

    await _loadInstagramRoot(controller);

    final readyCookies = await InstagramWebViewBridge.readCookieSnapshot(
      cookieManager: _cookieManager,
      controller: controller,
    );

    if (!readyCookies.hasRequiredCookies) {
      throw AppException(
        AppExceptionType.missingSession,
        'Instagram browser transport is missing required cookies after session restore. ${readyCookies.presenceSummary}',
      );
    }
  }

  Future<InstagramTransportResponse> executeGet(Uri uri) async {
    final controller = await _requireController();
    return InstagramWebViewBridge.executeGet(
      controller: controller,
      cookieManager: _cookieManager,
      uri: uri,
      webAppId: _config.webAppId,
      requestLabel: 'Instagram browser transport response',
    );
  }

  Future<InstagramTransportResponse> executePost({
    required Uri uri,
    required Map<String, String> formData,
  }) async {
    final controller = await _requireController();
    return InstagramWebViewBridge.executePost(
      controller: controller,
      cookieManager: _cookieManager,
      uri: uri,
      formData: formData,
      webAppId: _config.webAppId,
      requestLabel: 'Instagram browser transport POST response',
    );
  }

  /// Executes JavaScript code in the WebView context and returns the result as a string.
  /// This allows making requests with Instagram's own cookies and tokens automatically included.
  Future<String?> evaluateJavascript(String source) async {
    final controller = await _requireController();
    final result = await controller.evaluateJavascript(source: source);
    return result?.toString();
  }

  /// Extracts the profile picture URL from the Instagram page DOM.
  /// This queries the page elements directly to find the logged-in user's avatar.
  Future<String?> extractProfilePictureFromPage() async {
    final controller = await _requireController();
    try {
      final result = await controller.evaluateJavascript(
        source: r'''
          (() => {
            // Try various selectors to find the profile picture in the Instagram page header
            const selectors = [
              // Header area profile picture
              'header img[alt*="profile picture"]',
              'header img[alt*="Profile picture"]',
              'header img[alt*="profile"]',
              // SVG with profile picture label
              'svg[aria-label="profile picture"] image',
              'svg[aria-label="Profile Picture"] image',
              // Generic profile selectors
              'img[data-testid="user-avatar"]',
              // Avatar in the user menu
              'div[role="menu"] img[src*="instagram"]',
              // Try to find in the page's initial data
            ];

            for (const sel of selectors) {
              const el = document.querySelector(sel);
              if (el) {
                // For SVG, we need to get the href/xlink:href
                if (el.href) return el.href.baseVal || el.href.baseURI;
                if (el.getAttribute('xlink:href')) return el.getAttribute('xlink:href');
                if (el.src) return el.src;
              }
            }

            // Try window.__INITIAL_DATA__ for profile picture
            try {
              if (window.__INITIAL_DATA__) {
                const data = window.__INITIAL_DATA__;
                // Navigate through the data structure
                if (data.data?.user?.profile_pic_url) return data.data.user.profile_pic_url;
                if (data.user?.profile_pic_url) return data.user.profile_pic_url;
              }
            } catch(e) {}

            // Try window._sharedData (older format)
            try {
              if (window._sharedData) {
                const data = window._sharedData;
                if (data.entry_data?.ProfilePage?.[0]?.graphql?.user?.profile_pic_url) {
                  return data.entry_data.ProfilePage[0].graphql.user.profile_pic_url;
                }
              }
            } catch(e) {}

            return null;
          })();
        ''',
      );

      if (result != null && result.isNotEmpty && result != 'null') {
        debugPrint('Extracted profile picture from page: $result');
        return result;
      }
    } catch (error) {
      debugPrint('Failed to extract profile picture from page: $error');
    }
    return null;
  }

  /// Navigates to a specific path on Instagram and extracts the profile picture.
  Future<String?> getProfilePictureForUser(String username) async {
    final controller = await _requireController();
    try {
      // Navigate to the user's profile page
      await controller.loadUrl(
        urlRequest: URLRequest(url: WebUri('https://www.instagram.com/$username/')),
      );

      // Wait for page to load
      await Future.delayed(const Duration(seconds: 2));

      // Extract profile picture
      return await controller.evaluateJavascript(
        source: r'''
          (() => {
            const selectors = [
              'main article img[alt*="$username"]',
              'main img[alt*="profile picture"]',
              'img[data-testid="user-avatar"]',
              'header img[alt*="profile picture"]',
            ];

            for (const sel of selectors) {
              const el = document.querySelector(sel);
              if (el && el.src) return el.src;
            }
            return null;
          })();
        ''',
      );
    } catch (error) {
      debugPrint('Failed to get profile picture for $username: $error');
      return null;
    }
  }

  Future<void> clear() async {
    _completePendingLoadStop();
    await InstagramWebViewBridge.clearBrowserState(
      cookieManager: _cookieManager,
    );
  }

  void attachController(InAppWebViewController controller) {
    if (_controllerCompleter.isCompleted) {
      return;
    }

    _controllerCompleter.complete(controller);
  }

  void handleLoadStop(WebUri? url) {
    if (!InstagramWebViewBridge.isInstagramUrl(url?.toString() ?? '')) {
      return;
    }

    _hasLoadedInstagram = true;
    _completePendingLoadStop();
  }

  void handleReceivedError(WebResourceRequest request, WebResourceError error) {
    if (request.isForMainFrame == false) {
      return;
    }

    final completer = _pendingLoadStopCompleter;
    if (completer == null || completer.isCompleted) {
      return;
    }

    completer.completeError(
      AppException(
        AppExceptionType.unknown,
        'The hidden Instagram browser failed while loading ${request.url}: ${error.description}',
      ),
    );
  }

  Future<InAppWebViewController> _requireController() async {
    try {
      return await _controllerCompleter.future.timeout(_config.timeout);
    } on TimeoutException catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.unknown,
        'The hidden Instagram browser did not become ready in time.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> _loadInstagramRoot(InAppWebViewController controller) async {
    // Skip if we've already successfully loaded Instagram
    if (_hasLoadedInstagram) {
      debugPrint('Instagram browser transport: already loaded Instagram previously, skipping');
      return;
    }

    // Check if already on Instagram to avoid reloading the same URL
    // which wouldn't trigger a load-stop event
    // Use contains instead of startsWith to handle URLs with or without trailing slash
    try {
      final currentUrl = await controller.getUrl();
      final urlString = currentUrl?.toString() ?? '';
      if (urlString.contains('instagram.com')) {
        _hasLoadedInstagram = true;
        debugPrint('Instagram browser transport: already on Instagram (url: $urlString), skipping reload');
        return;
      }
    } catch (_) {
      // Ignore errors when getting URL, proceed with loading
    }

    final completer = Completer<void>();
    _pendingLoadStopCompleter = completer;

    try {
      await controller.loadUrl(
        urlRequest: URLRequest(url: WebUri(instagramBaseUrl)),
      );
      await completer.future.timeout(_config.timeout);
      _hasLoadedInstagram = true;

      // Extract form tokens (fb_dtsg, jazoest, lsd) after page load
      _formTokens = await InstagramWebViewBridge.extractFormTokens(controller);
      debugPrint('Instagram browser transport: extracted form tokens: fb_dtsg=${_formTokens['fb_dtsg'] ?? "null"}, jazoest=${_formTokens['jazoest'] ?? "null"}, lsd=${_formTokens['lsd'] ?? "null"}');
    } on TimeoutException catch (error, stackTrace) {
      // If timeout, assume we're already on Instagram (the load-stop didn't fire
      // because we were already on the same URL). Mark as loaded and continue.
      debugPrint('Instagram browser transport: timeout loading Instagram, assuming already loaded');
      _hasLoadedInstagram = true;

      // Try to extract form tokens anyway
      _formTokens = await InstagramWebViewBridge.extractFormTokens(controller);
      debugPrint('Instagram browser transport: extracted form tokens after timeout: fb_dtsg=${_formTokens['fb_dtsg'] ?? "null"}, jazoest=${_formTokens['jazoest'] ?? "null"}, lsd=${_formTokens['lsd'] ?? "null"}');
    } finally {
      if (identical(_pendingLoadStopCompleter, completer)) {
        _pendingLoadStopCompleter = null;
      }
    }
  }

  void _completePendingLoadStop() {
    final completer = _pendingLoadStopCompleter;
    if (completer == null || completer.isCompleted) {
      _pendingLoadStopCompleter = null;
      return;
    }

    completer.complete();
    _pendingLoadStopCompleter = null;
  }
}

class InstagramBrowserTransportHost extends StatelessWidget {
  const InstagramBrowserTransportHost({super.key, required this.transport});

  final InstagramBrowserTransport transport;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomRight,
      child: IgnorePointer(
        child: Opacity(
          opacity: 0.01,
          child: SizedBox(
            width: 1,
            height: 1,
            child: InAppWebView(
              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                useShouldOverrideUrlLoading: false,
                mediaPlaybackRequiresUserGesture: false,
                transparentBackground: true,
              ),
              onWebViewCreated: transport.attachController,
              onLoadStop: (controller, url) => transport.handleLoadStop(url),
              onReceivedError: (controller, request, error) {
                transport.handleReceivedError(request, error);
              },
            ),
          ),
        ),
      ),
    );
  }
}

class InstagramWebViewBridge {
  const InstagramWebViewBridge._();

  static Future<void> clearBrowserState({
    required CookieManager cookieManager,
  }) async {
    try {
      await InAppWebViewController.clearAllCache();
      await WebStorageManager.instance().deleteAllData();
      await cookieManager.deleteAllCookies();
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.unknown,
        'The app could not reset the Instagram browser state.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  static Future<void> prepareFreshLogin({
    required CookieManager cookieManager,
    required InAppWebViewController controller,
  }) async {
    await clearBrowserState(cookieManager: cookieManager);
    await controller.loadUrl(
      urlRequest: URLRequest(url: WebUri(instagramLoginUrl)),
    );
  }

  static Future<void> restoreSessionCookies({
    required CookieManager cookieManager,
    required InAppWebViewController controller,
    required InstagramSession session,
  }) async {
    try {
      for (final entry in session.cookies.entries) {
        if (entry.key.isEmpty || entry.value.isEmpty) {
          continue;
        }

        final didSetCookie = await cookieManager.setCookie(
          url: WebUri(instagramBaseUrl),
          name: entry.key,
          value: entry.value,
          domain: '.instagram.com',
          path: '/',
          isSecure: true,
          webViewController: controller,
        );

        if (!didSetCookie) {
          throw AppException(
            AppExceptionType.webViewCookieUnavailable,
            'The app could not restore the Instagram cookie ${entry.key}.',
          );
        }
      }
    } on AppException {
      rethrow;
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.webViewCookieUnavailable,
        'The app could not restore the stored Instagram session into the browser.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  static Future<InstagramCookieSnapshot> readCookieSnapshot({
    required CookieManager cookieManager,
    required InAppWebViewController controller,
  }) async {
    try {
      final cookies = await cookieManager.getCookies(
        url: WebUri(instagramBaseUrl),
        webViewController: controller,
      );
      return InstagramCookieSnapshot.fromCookies(cookies);
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.webViewCookieUnavailable,
        'Instagram cookies could not be read from the web view.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  static Future<InstagramBrowserIdentity> captureBrowserIdentity(
    InAppWebViewController controller,
  ) async {
    try {
      final result = await controller.evaluateJavascript(
        source: r'''
          (() => {
            const ua = navigator.userAgent || null;
            const uaData = navigator.userAgentData;
            const secChUa = Array.isArray(uaData?.brands)
              ? uaData.brands.map((brand) => '"' + brand.brand + '";v="' + brand.version + '"').join(', ')
              : null;
            const secChUaMobile = uaData?.mobile === true
              ? '?1'
              : uaData?.mobile === false
                ? '?0'
                : null;
            const secChUaPlatform = uaData?.platform ? '"' + uaData.platform + '"' : null;

            return JSON.stringify({
              userAgent: ua,
              secChUa,
              secChUaMobile,
              secChUaPlatform,
            });
          })();
        ''',
      );

      final decoded = result is String ? jsonDecode(result) : result;
      if (decoded is Map) {
        return InstagramBrowserIdentity.fromJson(
          Map<String, dynamic>.from(decoded),
        );
      }
    } catch (error, stackTrace) {
      logDiagnostic(
        'Failed to capture Instagram browser identity: $error\n$stackTrace',
      );
    }

    return const InstagramBrowserIdentity();
  }

  /// Extracts fb_dtsg, jazoest, and lsd tokens from the Instagram page
  static Future<Map<String, String>> extractFormTokens(
    InAppWebViewController controller,
  ) async {
    try {
      // First try hidden input fields
      final result = await controller.evaluateJavascript(
        source: r'''
          (() => {
            const getInputValue = (name) => {
              const input = document.querySelector(`input[name="${name}"]`);
              return input ? input.value : null;
            };
            return JSON.stringify({
              fb_dtsg: getInputValue('fb_dtsg'),
              jazoest: getInputValue('jazoest'),
              lsd: getInputValue('lsd'),
            });
          })();
        ''',
      );

      if (result is String) {
        final decoded = jsonDecode(result) as Map<String, dynamic>;
        final tokens = decoded.map((key, value) => MapEntry(key, value?.toString() ?? ''));

        // If we got valid tokens, return them
        if ((tokens['fb_dtsg'] ?? '').isNotEmpty) {
          return tokens;
        }
      }

      // If input fields didn't work, try window.__INITIAL_DATA__ or window._sharedData
      final windowDataResult = await controller.evaluateJavascript(
        source: r'''
          (() => {
            let data = null;
            // Try various sources for the tokens
            if (window.__INITIAL_DATA__) {
              data = window.__INITIONAL_DATA__;
            } else if (window._sharedData) {
              data = window._sharedData;
            }
            return JSON.stringify(data);
          })();
        ''',
      );

      // Log what we found for debugging
      logDiagnostic('Window data result: $windowDataResult');
    } catch (error, stackTrace) {
      logDiagnostic(
        'Failed to extract form tokens: $error\n$stackTrace',
      );
    }
    return {};
  }

  static Future<InstagramTransportResponse> executePost({
    required InAppWebViewController controller,
    required CookieManager cookieManager,
    required Uri uri,
    required Map<String, String> formData,
    required String webAppId,
    String requestLabel = 'Instagram browser POST response',
  }) async {
    try {
      // Convert form data to URL-encoded string
      final formBody = formData.entries
          .map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
          .join('&');

      final result = await controller.callAsyncJavaScript(
        functionBody: '''
          const readCookie = (name) => {
            const prefix = name + '=';
            const cookie = document.cookie
              .split('; ')
              .find((entry) => entry.startsWith(prefix));
            return cookie
              ? decodeURIComponent(cookie.substring(prefix.length))
              : '';
          };

          const response = await fetch(uri, {
            method: 'POST',
            credentials: 'include',
            headers: {
              'Accept': '*/*',
              'Content-Type': 'application/x-www-form-urlencoded',
              'X-CSRFToken': readCookie('csrftoken'),
              'X-IG-App-ID': webAppId,
              'X-Requested-With': 'XMLHttpRequest',
              'Origin': 'https://www.instagram.com',
              'Referer': 'https://www.instagram.com/',
            },
            body: formBody,
          });
          const body = await response.text();
          const headers = {};
          response.headers.forEach((value, key) => {
            headers[key.toLowerCase()] = value;
          });

          return {
            statusCode: response.status,
            body,
            headers,
          };
        ''',
        arguments: <String, dynamic>{
          'uri': uri.toString(),
          'formBody': formBody,
          'webAppId': webAppId,
        },
      );

      if (result == null) {
        throw const AppException(
          AppExceptionType.unknown,
          'Instagram POST request returned no response from the WebView.',
        );
      }

      final asyncError = _readString(result.error);
      if (asyncError != null) {
        throw AppException(
          AppExceptionType.unknown,
          'The Instagram POST request failed inside the WebView: $asyncError',
        );
      }

      if (result.value is! Map) {
        throw const AppException(
          AppExceptionType.unknown,
          'Instagram POST request returned an unexpected browser response.',
        );
      }

      final payload = Map<String, dynamic>.from(result.value as Map);
      final statusCode = _readInt(payload['statusCode']);
      if (statusCode == null) {
        throw const AppException(
          AppExceptionType.unknown,
          'Instagram POST request returned an invalid status code from the WebView.',
        );
      }

      final cookieSnapshot = await readCookieSnapshot(
        cookieManager: cookieManager,
        controller: controller,
      );
      final response = InstagramTransportResponse(
        statusCode: statusCode,
        body: payload['body']?.toString() ?? '',
        headers: _readStringMap(payload['headers']),
        cookies: Map<String, String>.from(cookieSnapshot.cookies),
      );
      logDiagnostic(
        '$requestLabel: '
        'status=${response.statusCode} '
        'cookies=${cookieSnapshot.presenceSummary}',
      );
      return response;
    } on AppException {
      rethrow;
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.unknown,
        'The app could not run the Instagram POST request inside the embedded browser.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  static Future<InstagramTransportResponse> executeGet({
    required InAppWebViewController controller,
    required CookieManager cookieManager,
    required Uri uri,
    required String webAppId,
    String requestLabel = 'Instagram browser response',
  }) async {
    try {
      final result = await controller.callAsyncJavaScript(
        functionBody: '''
          const readCookie = (name) => {
            const prefix = name + '=';
            const cookie = document.cookie
              .split('; ')
              .find((entry) => entry.startsWith(prefix));
            return cookie
              ? decodeURIComponent(cookie.substring(prefix.length))
              : '';
          };

          const response = await fetch(uri, {
            credentials: 'include',
            headers: {
              'Accept': '*/*',
              'X-CSRFToken': readCookie('csrftoken'),
              'X-IG-App-ID': webAppId,
              'X-Requested-With': 'XMLHttpRequest',
            },
          });
          const body = await response.text();
          const headers = {};
          response.headers.forEach((value, key) => {
            headers[key.toLowerCase()] = value;
          });

          return {
            statusCode: response.status,
            body,
            headers,
          };
        ''',
        arguments: <String, dynamic>{
          'uri': uri.toString(),
          'webAppId': webAppId,
        },
      );

      if (result == null) {
        throw const AppException(
          AppExceptionType.unknown,
          'Instagram request returned no response from the WebView.',
        );
      }

      final asyncError = _readString(result.error);
      if (asyncError != null) {
        throw AppException(
          AppExceptionType.unknown,
          'The Instagram request failed inside the WebView: $asyncError',
        );
      }

      if (result.value is! Map) {
        throw const AppException(
          AppExceptionType.unknown,
          'Instagram request returned an unexpected browser response.',
        );
      }

      final payload = Map<String, dynamic>.from(result.value as Map);
      final statusCode = _readInt(payload['statusCode']);
      if (statusCode == null) {
        throw const AppException(
          AppExceptionType.unknown,
          'Instagram request returned an invalid status code from the WebView.',
        );
      }

      final cookieSnapshot = await readCookieSnapshot(
        cookieManager: cookieManager,
        controller: controller,
      );
      final response = InstagramTransportResponse(
        statusCode: statusCode,
        body: payload['body']?.toString() ?? '',
        headers: _readStringMap(payload['headers']),
        cookies: Map<String, String>.from(cookieSnapshot.cookies),
      );
      logDiagnostic(
        '$requestLabel: '
        'status=${response.statusCode} '
        'cookies=${cookieSnapshot.presenceSummary}',
      );
      return response;
    } on AppException {
      rethrow;
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.unknown,
        'The app could not run the Instagram request inside the embedded browser.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  static bool isInstagramUrl(String url) {
    final uri = Uri.tryParse(url);
    final host = uri?.host.toLowerCase();
    return host == 'instagram.com' || host == 'www.instagram.com';
  }

  static void logDiagnostic(String message) {
    debugPrint(Redactor.redact(message));
  }
}

class InstagramCookieSnapshot {
  const InstagramCookieSnapshot(this.cookies);

  factory InstagramCookieSnapshot.fromCookies(List<Cookie> cookies) {
    return InstagramCookieSnapshot(<String, String>{
      for (final cookie in cookies)
        if (cookie.name.isNotEmpty &&
            (cookie.value?.toString() ?? '').isNotEmpty)
          cookie.name: cookie.value.toString(),
    });
  }

  final Map<String, String> cookies;

  bool get hasSessionId => (cookies['sessionid'] ?? '').isNotEmpty;
  bool get hasCsrfToken => (cookies['csrftoken'] ?? '').isNotEmpty;
  bool get hasDsUserId => (cookies['ds_user_id'] ?? '').isNotEmpty;
  bool get hasRequiredCookies => hasSessionId && hasCsrfToken && hasDsUserId;

  String get presenceSummary =>
      'sessionid present: $hasSessionId, '
      'csrftoken present: $hasCsrfToken, '
      'ds_user_id present: $hasDsUserId';

  bool matchesRequiredCookies(InstagramSession session) {
    return (cookies['sessionid'] ?? '') == (session.sessionId ?? '') &&
        (cookies['csrftoken'] ?? '') == (session.csrfToken ?? '') &&
        (cookies['ds_user_id'] ?? '') == (session.dsUserId ?? '');
  }

  InstagramSession? toSession({
    String? username,
    InstagramBrowserIdentity? browserIdentity,
  }) {
    return InstagramSession.fromCookieMap(
      cookies,
      username: username,
      browserUserAgent: browserIdentity?.userAgent,
      secChUa: browserIdentity?.secChUa,
      secChUaMobile: browserIdentity?.secChUaMobile,
      secChUaPlatform: browserIdentity?.secChUaPlatform,
    );
  }
}

class InstagramBrowserIdentity {
  const InstagramBrowserIdentity({
    this.userAgent,
    this.secChUa,
    this.secChUaMobile,
    this.secChUaPlatform,
  });

  factory InstagramBrowserIdentity.fromJson(Map<String, dynamic> json) {
    return InstagramBrowserIdentity(
      userAgent: _readString(json['userAgent']),
      secChUa: _readString(json['secChUa']),
      secChUaMobile: _readString(json['secChUaMobile']),
      secChUaPlatform: _readString(json['secChUaPlatform']),
    );
  }

  final String? userAgent;
  final String? secChUa;
  final String? secChUaMobile;
  final String? secChUaPlatform;

  String get summary =>
      'userAgent: ${userAgent ?? '(missing)'}, '
      'sec-ch-ua: ${secChUa ?? '(missing)'}, '
      'sec-ch-ua-mobile: ${secChUaMobile ?? '(missing)'}, '
      'sec-ch-ua-platform: ${secChUaPlatform ?? '(missing)'}';
}

String? _readString(dynamic value) {
  if (value == null) {
    return null;
  }

  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

int? _readInt(dynamic value) {
  if (value is int) {
    return value;
  }

  if (value is num) {
    return value.toInt();
  }

  return int.tryParse(value?.toString() ?? '');
}

Map<String, String> _readStringMap(dynamic value) {
  if (value is! Map) {
    return const <String, String>{};
  }

  return value.map(
    (key, mapValue) => MapEntry(key.toString(), mapValue.toString()),
  );
}
