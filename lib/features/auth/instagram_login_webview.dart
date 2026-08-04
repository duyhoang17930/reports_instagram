import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../core/errors/app_exception.dart';
import '../../core/logging/redactor.dart';
import '../instagram/instagram_browser_transport.dart';
import 'instagram_login_result.dart';

class InstagramLoginWebViewPage extends StatefulWidget {
  const InstagramLoginWebViewPage({super.key});

  @override
  State<InstagramLoginWebViewPage> createState() =>
      _InstagramLoginWebViewPageState();
}

class _InstagramLoginWebViewPageState extends State<InstagramLoginWebViewPage> {
  final CookieManager _cookieManager = CookieManager.instance();

  WebUri? _lastVisitedUrl;
  int _progress = 0;
  bool _isFinishing = false;
  bool _isPreparingBrowser = true;
  bool _isValidatingSession = false;
  String? _pageError;
  String? _statusMessage;
  _InstagramAuthRouteState _routeState = _InstagramAuthRouteState.none;
  String? _lastValidationAttemptKey;

  @override
  Widget build(BuildContext context) {
    return PopScope<InstagramLoginResult>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _finishWithBackNavigationResult();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Instagram sign in'),
          actions: <Widget>[
            IconButton(
              onPressed: _finishWithBackNavigationResult,
              icon: const Icon(Icons.close),
              tooltip: 'Close',
            ),
          ],
        ),
        body: Column(
          children: <Widget>[
            if (_showProgressBar)
              LinearProgressIndicator(value: _progressValue),
            if (_statusMessage != null)
              _BannerMessage(
                backgroundColor: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest,
                foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
                icon: Icons.info_outline,
                message: _statusMessage!,
              ),
            if (_pageError != null)
              _BannerMessage(
                backgroundColor: Theme.of(context).colorScheme.errorContainer,
                foregroundColor: Theme.of(context).colorScheme.onErrorContainer,
                icon: Icons.error_outline,
                message: _pageError!,
              ),
            Expanded(
              child: InAppWebView(
                initialSettings: InAppWebViewSettings(
                  javaScriptEnabled: true,
                  clearCache: true,
                  useShouldOverrideUrlLoading: false,
                  mediaPlaybackRequiresUserGesture: false,
                ),
                onWebViewCreated: (controller) {
                  _handleWebViewCreated(controller);
                },
                onLoadStart: (controller, url) => _handleTopLevelNavigation(
                  controller: controller,
                  url: url,
                  source: 'load-start',
                ),
                onLoadStop: (controller, url) => _handleTopLevelNavigation(
                  controller: controller,
                  url: url,
                  source: 'load-stop',
                ),
                onUpdateVisitedHistory: (controller, url, isReload) =>
                    _handleTopLevelNavigation(
                      controller: controller,
                      url: url,
                      source: isReload == true ? 'history-reload' : 'history',
                    ),
                onNavigationResponse: (controller, navigationResponse) async {
                  final response = navigationResponse.response;
                  if (navigationResponse.isForMainFrame) {
                    _logDiagnostic(
                      'Instagram navigation response: '
                      'url=${response?.url ?? 'unknown'} '
                      'status=${response?.statusCode ?? 'unknown'} '
                      'mime=${response?.mimeType ?? 'unknown'}',
                    );
                  }

                  return NavigationResponseAction.ALLOW;
                },
                onReceivedHttpError: (controller, request, response) {
                  _handleHttpError(
                    controller: controller,
                    request: request,
                    response: response,
                  );
                },
                onProgressChanged: (controller, progress) {
                  if (!mounted) {
                    return;
                  }
                  setState(() {
                    _progress = progress;
                  });
                },
                onReceivedError: (controller, request, error) {
                  _logDiagnostic(
                    'Instagram WebView error: '
                    '${error.type} ${request.url} ${error.description}',
                  );

                  if (!mounted) {
                    return;
                  }

                  setState(() {
                    _pageError =
                        'Instagram WebView error at ${request.url}: '
                        '${error.description}';
                  });
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool get _showProgressBar {
    return _isPreparingBrowser || _isValidatingSession || _progress < 100;
  }

  double? get _progressValue {
    if (_isPreparingBrowser || _isValidatingSession || _progress == 0) {
      return null;
    }

    return _progress / 100;
  }

  Future<void> _handleWebViewCreated(InAppWebViewController controller) async {
    try {
      final settings = await controller.getSettings();
      _logDiagnostic(
        'Instagram WebView configured user agent: '
        '${settings?.userAgent ?? '(default)'}',
      );
    } catch (error, stackTrace) {
      _logDiagnostic(
        'Failed to read Instagram WebView settings: $error\n$stackTrace',
      );
    }

    await _prepareFreshLogin(controller);
  }

  Future<void> _prepareFreshLogin(InAppWebViewController controller) async {
    if (mounted) {
      setState(() {
        _isPreparingBrowser = true;
        _pageError = null;
        _statusMessage = 'Preparing a fresh Instagram login...';
        _lastValidationAttemptKey = null;
      });
    }

    try {
      await InstagramWebViewBridge.prepareFreshLogin(
        cookieManager: _cookieManager,
        controller: controller,
      );
      final remainingCookies = await InstagramWebViewBridge.readCookieSnapshot(
        cookieManager: _cookieManager,
        controller: controller,
      );
      _logDiagnostic(
        'Instagram cookies after reset: ${remainingCookies.presenceSummary}',
      );
      _logDiagnostic('Instagram login browser was reset before a fresh login.');
    } catch (error, stackTrace) {
      _logDiagnostic(
        'Failed to prepare a fresh Instagram login: $error\n$stackTrace',
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _pageError =
            'The app could not clear Instagram WebView cookies and cache before sign in.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isPreparingBrowser = false;
          if (_routeState == _InstagramAuthRouteState.none) {
            _statusMessage = null;
          }
        });
      }
    }
  }

  Future<void> _handleTopLevelNavigation({
    required InAppWebViewController controller,
    required WebUri? url,
    required String source,
  }) async {
    if (_isFinishing) {
      return;
    }

    _lastVisitedUrl = url;
    final urlString = url?.toString() ?? '';

    if (mounted && source == 'load-start') {
      setState(() {
        _pageError = null;
      });
    }

    _logDiagnostic('Instagram top-level navigation [$source]: $urlString');
    _updateRouteState(urlString);

    if (!_isInstagramUrl(urlString)) {
      return;
    }

    try {
      final cookieSnapshot = await _readCookieSnapshot(controller);
      _logDiagnostic(
        'Instagram cookie presence after $source at $urlString: '
        '${cookieSnapshot.presenceSummary}',
      );

      if (!cookieSnapshot.hasRequiredCookies) {
        _setWaitingForCookiesMessage(cookieSnapshot);
        return;
      }

      if (!_shouldAttemptValidation(source)) {
        return;
      }

      await _completeCapturedSession(
        controller: controller,
        cookieSnapshot: cookieSnapshot,
        currentUrl: urlString,
      );
    } on AppException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _pageError = AppErrorText.describe(error);
      });
    }
  }

  Future<void> _completeCapturedSession({
    required InAppWebViewController controller,
    required InstagramCookieSnapshot cookieSnapshot,
    required String currentUrl,
  }) async {
    final validationAttemptKey = _buildValidationAttemptKey(
      cookieSnapshot: cookieSnapshot,
      currentUrl: currentUrl,
    );
    if (_isValidatingSession ||
        _lastValidationAttemptKey == validationAttemptKey) {
      return;
    }

    final browserIdentity = await _captureBrowserIdentity(controller);
    _logDiagnostic('Instagram browser identity: ${browserIdentity.summary}');

    // Try to get profile picture from Instagram page using JavaScript
    String? profilePictureUrl;
    try {
      final profileResult = await controller.evaluateJavascript(source: r'''
        (() => {
          // Try to find profile picture from various Instagram elements
          const selectors = [
            'img[data-testid="user-avatar"]',
            'header img',
            'svg[aria-label="profile picture"]',
            'img[alt*="profile picture"]',
            'img[alt*="Profile picture"]'
          ];
          for (const sel of selectors) {
            const el = document.querySelector(sel);
            if (el && el.src) return el.src;
          }
          // Try from window.__INITIAL_DATA__ or similar
          try {
            if (window.__INITIAL_DATA__) {
              const user = window.__INITIAL_DATA__.data?.user;
              if (user?.profile_pic_url) return user.profile_pic_url;
            }
          } catch(e) {}
          return null;
        })();
      ''');
      if (profileResult != null && profileResult.isNotEmpty && profileResult != 'null') {
        profilePictureUrl = profileResult;
        _logDiagnostic('Profile picture from page: $profilePictureUrl');
      }
    } catch (e) {
      _logDiagnostic('Failed to get profile picture: $e');
    }

    // Get username from URL or page
    var username = _extractUsername(_lastVisitedUrl?.toString() ?? '');

    // Try to get username from page if not from URL
    if (username == null) {
      try {
        final usernameResult = await controller.evaluateJavascript(source: r'''
          (() => {
            // Try to get username from various sources
            // 1. From header username element
            const headerUsername = document.querySelector('header a[href*="/"]');
            if (headerUsername) {
              const href = headerUsername.getAttribute('href');
              if (href && href !== '/') {
                return href.replace('/', '');
              }
            }
            // 2. From the page's data
            const scripts = document.querySelectorAll('script[type="application/json"]');
            for (const script of scripts) {
              try {
                const data = JSON.parse(script.textContent);
                if (data?.data?.user?.username) return data.data.user.username;
                if (data?.data?.viewer?.username) return data.data.viewer.username;
              } catch(e) {}
            }
            // 3. Try from __INITIAL_DATA__
            try {
              if (window.__INITIAL_DATA__) {
                const data = window.__INITIAL_DATA__;
                if (data?.data?.user?.username) return data.data.user.username;
              }
            } catch(e) {}
            // 4. Try from the page body data
            const bodyData = document.body.getAttribute('data-json');
            if (bodyData) {
              try {
                const data = JSON.parse(bodyData);
                if (data?.user?.username) return data.user.username;
              } catch(e) {}
            }
            return null;
          })();
        ''');
        if (usernameResult != null && usernameResult.isNotEmpty && usernameResult != 'null') {
          username = usernameResult;
          _logDiagnostic('Username from page: $username');
        }
      } catch (e) {
        _logDiagnostic('Failed to get username from page: $e');
      }
    }

    // If still no username, try to extract from cookies (ds_user_id)
    if (username == null) {
      final dsUserId = cookieSnapshot.cookies['ds_user_id'];
      if (dsUserId != null) {
        // We can't get username from ds_user_id alone, so log this
        _logDiagnostic('Could not extract username, using userId: $dsUserId');
      }
    }

    final session = cookieSnapshot.toSession(
      username: username,
      browserIdentity: browserIdentity,
    )?.copyWith(profilePictureUrl: profilePictureUrl);
    if (session == null) {
      _setWaitingForCookiesMessage(cookieSnapshot);
      return;
    }

    if (mounted) {
      setState(() {
        _isValidatingSession = true;
        _pageError = null;
        _statusMessage =
            'Required Instagram cookies captured. Returning to the app...';
        _lastValidationAttemptKey = validationAttemptKey;
      });
    }

    try {
      _finish(InstagramLoginResult.success(session));
    } finally {
      if (mounted) {
        setState(() {
          _isValidatingSession = false;
        });
      }
    }
  }

  String _buildValidationAttemptKey({
    required InstagramCookieSnapshot cookieSnapshot,
    required String currentUrl,
  }) {
    final uri = Uri.tryParse(currentUrl);
    final normalizedPath = uri == null
        ? currentUrl
        : uri.replace(query: null, fragment: null).toString();

    return [
      cookieSnapshot.cookies['sessionid'] ?? '',
      cookieSnapshot.cookies['csrftoken'] ?? '',
      cookieSnapshot.cookies['ds_user_id'] ?? '',
      _routeState.name,
      normalizedPath,
    ].join('|');
  }

  Future<void> _handleHttpError({
    required InAppWebViewController controller,
    required WebResourceRequest request,
    required WebResourceResponse response,
  }) async {
    final url = request.url.toString();
    final statusCode = response.statusCode;
    final contentType = response.contentType ?? 'unknown';

    debugPrint(
      'Instagram HTTP error: ${statusCode ?? 'unknown'} ${request.url}',
    );
    _logDiagnostic(
      'Instagram HTTP error response: '
      'url=$url status=${statusCode ?? 'unknown'} mime=$contentType',
    );

    if (request.isForMainFrame == false) {
      return;
    }

    final cookieSnapshot = await _readCookieSnapshot(controller);

    if (statusCode == 400) {
      final bodyPreview = await _buildHttpErrorBodyPreview(
        controller,
        response,
      );
      final diagnostic = [
        'Instagram HTTP 400 diagnostics',
        'Failing URL: $url',
        'Response body preview: $bodyPreview',
        'sessionid present: ${cookieSnapshot.hasSessionId}',
        'csrftoken present: ${cookieSnapshot.hasCsrfToken}',
        'ds_user_id present: ${cookieSnapshot.hasDsUserId}',
      ].join('\n');

      if (!mounted) {
        return;
      }

      setState(() {
        _pageError = diagnostic;
      });
      return;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _pageError =
          'Instagram HTTP error ${statusCode ?? 'unknown'} at $url (MIME: $contentType).';
    });
  }

  Future<InstagramCookieSnapshot> _readCookieSnapshot(
    InAppWebViewController controller,
  ) {
    return InstagramWebViewBridge.readCookieSnapshot(
      cookieManager: _cookieManager,
      controller: controller,
    );
  }

  Future<InstagramBrowserIdentity> _captureBrowserIdentity(
    InAppWebViewController controller,
  ) {
    return InstagramWebViewBridge.captureBrowserIdentity(controller);
  }

  Future<String> _buildHttpErrorBodyPreview(
    InAppWebViewController controller,
    WebResourceResponse response,
  ) async {
    String? body;

    final responseData = response.data;
    if (responseData != null && responseData.isNotEmpty) {
      body = utf8.decode(responseData, allowMalformed: true);
    }

    body ??= await controller.getHtml();

    final trimmed = body?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return '(response body unavailable)';
    }

    final preview = trimmed.length > 500
        ? '${trimmed.substring(0, 500)}…'
        : trimmed;
    return Redactor.redact(preview.replaceAll(RegExp(r'\s+'), ' '));
  }

  void _setWaitingForCookiesMessage(InstagramCookieSnapshot cookieSnapshot) {
    if (!mounted || _routeState != _InstagramAuthRouteState.none) {
      return;
    }

    setState(() {
      _statusMessage =
          'Waiting for a complete Instagram session before validation. ${cookieSnapshot.presenceSummary}';
    });
  }

  bool _shouldAttemptValidation(String source) {
    return source == 'load-stop';
  }

  void _updateRouteState(String url) {
    final nextState = _routeStateFromUrl(url);
    if (!mounted || nextState == _routeState) {
      return;
    }

    setState(() {
      _routeState = nextState;
      _statusMessage = _routeStateMessage(nextState);
      if (nextState == _InstagramAuthRouteState.none && !_isValidatingSession) {
        _statusMessage = null;
      }
    });
  }

  void _finishWithBackNavigationResult() {
    if (_isFinishing) {
      return;
    }

    switch (_routeState) {
      case _InstagramAuthRouteState.challenge:
        _finish(InstagramLoginResult.challengeRequired());
        return;
      case _InstagramAuthRouteState.checkpoint:
        _finish(InstagramLoginResult.checkpointRequired());
        return;
      case _InstagramAuthRouteState.twoFactor:
        _finish(InstagramLoginResult.twoFactorIncomplete());
        return;
      case _InstagramAuthRouteState.consent:
        _finish(InstagramLoginResult.consentRequired());
        return;
      case _InstagramAuthRouteState.none:
        break;
    }

    _finish(InstagramLoginResult.canceled());
  }

  _InstagramAuthRouteState _routeStateFromUrl(String url) {
    if (url.contains('/checkpoint/')) {
      return _InstagramAuthRouteState.checkpoint;
    }
    if (url.contains('/challenge/')) {
      return _InstagramAuthRouteState.challenge;
    }
    if (url.contains('/accounts/two_factor/')) {
      return _InstagramAuthRouteState.twoFactor;
    }
    if (url.contains('/consent/') || url.contains('/accounts/consent')) {
      return _InstagramAuthRouteState.consent;
    }

    return _InstagramAuthRouteState.none;
  }

  String? _routeStateMessage(_InstagramAuthRouteState routeState) {
    switch (routeState) {
      case _InstagramAuthRouteState.challenge:
        return 'Instagram opened a challenge page. Complete it in the WebView to continue.';
      case _InstagramAuthRouteState.checkpoint:
        return 'Instagram opened a checkpoint page. Complete it in the WebView to continue.';
      case _InstagramAuthRouteState.twoFactor:
        return 'Instagram is asking for two-factor authentication. Complete it in the WebView to continue.';
      case _InstagramAuthRouteState.consent:
        return 'Instagram is asking for additional consent. Complete it in the WebView to continue.';
      case _InstagramAuthRouteState.none:
        return null;
    }
  }

  bool _isInstagramUrl(String url) {
    final uri = Uri.tryParse(url);
    final host = uri?.host.toLowerCase();
    return host == 'instagram.com' || host == 'www.instagram.com';
  }

  String? _extractUsername(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      return null;
    }

    final pathSegments = uri.pathSegments
        .where((segment) => segment.isNotEmpty)
        .toList();
    if (pathSegments.length == 1) {
      const reservedSegments = <String>{
        'accounts',
        'challenge',
        'checkpoint',
        'consent',
        'explore',
        'direct',
        'reels',
      };

      final username = pathSegments.first;
      if (!reservedSegments.contains(username)) {
        return username;
      }
    }

    return null;
  }

  void _finish(InstagramLoginResult result) {
    if (_isFinishing || !mounted) {
      return;
    }

    _isFinishing = true;
    Navigator.of(context).pop(result);
  }

  void _logDiagnostic(String message) {
    debugPrint(Redactor.redact(message));
  }
}

enum _InstagramAuthRouteState {
  none,
  challenge,
  checkpoint,
  twoFactor,
  consent,
}

class _BannerMessage extends StatelessWidget {
  const _BannerMessage({
    required this.backgroundColor,
    required this.foregroundColor,
    required this.icon,
    required this.message,
  });

  final Color backgroundColor;
  final Color foregroundColor;
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: backgroundColor,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: foregroundColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message, style: TextStyle(color: foregroundColor)),
          ),
        ],
      ),
    );
  }
}
