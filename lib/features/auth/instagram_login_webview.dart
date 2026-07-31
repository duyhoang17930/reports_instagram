import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../core/errors/app_exception.dart';
import '../instagram/instagram_models.dart';
import 'instagram_login_result.dart';

class InstagramLoginWebViewPage extends StatefulWidget {
  const InstagramLoginWebViewPage({super.key});

  @override
  State<InstagramLoginWebViewPage> createState() =>
      _InstagramLoginWebViewPageState();
}

class _InstagramLoginWebViewPageState extends State<InstagramLoginWebViewPage> {
  static const String _instagramBaseUrl = 'https://www.instagram.com/';
  static const String _instagramLoginUrl =
      'https://www.instagram.com/accounts/login/';

  final CookieManager _cookieManager = CookieManager.instance();

  WebUri? _lastVisitedUrl;
  int _progress = 0;
  bool _isFinishing = false;
  String? _pageError;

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
        body: Stack(
          children: <Widget>[
            InAppWebView(
              initialUrlRequest: URLRequest(url: WebUri(_instagramLoginUrl)),
              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                clearCache: false,
                useShouldOverrideUrlLoading: false,
                mediaPlaybackRequiresUserGesture: false,
              ),
              onLoadStart: (controller, url) => _checkForLoginCompletion(url),
              onLoadStop: (controller, url) => _checkForLoginCompletion(url),
              onUpdateVisitedHistory: (controller, url, isReload) =>
                  _checkForLoginCompletion(url),
              onProgressChanged: (controller, progress) {
                if (!mounted) {
                  return;
                }
                setState(() {
                  _progress = progress;
                });
              },
              onReceivedError: (controller, request, error) {
                if (!mounted) {
                  return;
                }
                setState(() {
                  _pageError = error.description;
                });
              },
            ),
            if (_progress < 100)
              LinearProgressIndicator(value: _progress == 0 ? null : _progress / 100),
            if (_pageError != null)
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  width: double.infinity,
                  color: Theme.of(context).colorScheme.errorContainer,
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _pageError!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _checkForLoginCompletion(WebUri? url) async {
    if (_isFinishing) {
      return;
    }

    _lastVisitedUrl = url;
    final urlString = url?.toString() ?? '';

    if (_isChallengeUrl(urlString)) {
      _finish(InstagramLoginResult.challengeRequired());
      return;
    }

    try {
      final session = await _readAuthenticatedSession();
      if (session != null) {
        _finish(InstagramLoginResult.success(session));
      }
    } on AppException catch (error) {
      _finish(InstagramLoginResult.error(error));
    }
  }

  Future<InstagramSession?> _readAuthenticatedSession() async {
    try {
      final cookies = await _cookieManager.getCookies(
        url: WebUri(_instagramBaseUrl),
      );
      if (cookies.isEmpty) {
        return null;
      }

      final cookieMap = <String, String>{
        for (final cookie in cookies)
          if (cookie.name.isNotEmpty && cookie.value.isNotEmpty)
            cookie.name: cookie.value,
      };

      return InstagramSession.fromCookieMap(
        cookieMap,
        username: _extractUsername(_lastVisitedUrl?.toString() ?? ''),
      );
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.webViewCookieUnavailable,
        'Instagram cookies could not be read from the web view.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  void _finishWithBackNavigationResult() {
    if (_isFinishing) {
      return;
    }

    final urlString = _lastVisitedUrl?.toString() ?? '';
    if (urlString.contains('/accounts/two_factor/')) {
      _finish(InstagramLoginResult.twoFactorIncomplete());
      return;
    }

    _finish(InstagramLoginResult.canceled());
  }

  bool _isChallengeUrl(String url) {
    return url.contains('/challenge/') || url.contains('/checkpoint/');
  }

  String? _extractUsername(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      return null;
    }

    final pathSegments = uri.pathSegments.where((segment) => segment.isNotEmpty).toList();
    if (pathSegments.length == 1) {
      const reservedSegments = <String>{
        'accounts',
        'challenge',
        'checkpoint',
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
}
