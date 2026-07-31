import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/errors/app_exception.dart';
import '../../core/storage/instagram_session_storage.dart';
import 'instagram_config.dart';
import 'instagram_models.dart';
import 'instagram_parser.dart';

class InstagramClient {
  InstagramClient({
    required InstagramSessionStore sessionStorage,
    http.Client? httpClient,
    InstagramClientConfig config = const InstagramClientConfig(),
  })  : _sessionStorage = sessionStorage,
        _httpClient = httpClient ?? http.Client(),
        _config = config;

  final InstagramSessionStore _sessionStorage;
  final http.Client _httpClient;
  final InstagramClientConfig _config;

  Future<InstagramSessionValidationResult> validateSession() async {
    final session = await _requireSession();
    final uri = Uri.https(
      'www.instagram.com',
      '/api/v1/accounts/current_user/',
      <String, String>{'edit': 'true'},
    );

    final response = await _sendAuthenticatedGet(
      uri: uri,
      session: session,
      referer: 'https://www.instagram.com/',
    );

    final validation = InstagramParser.parseValidationResponse(
      response.body,
      response.session,
    );

    if (validation.session != null) {
      await _sessionStorage.saveSession(validation.session!);
    }

    return validation;
  }

  Future<InstagramRelationshipPage> fetchFollowers({String? maxId}) async {
    final session = await _requireSession();
    final uri = Uri.https(
      'www.instagram.com',
      '/api/v1/friendships/${session.instagramUserId}/followers/',
      <String, String>{
        'count': '12',
        'search_surface': 'follow_list_page',
        if (maxId != null && maxId.isNotEmpty) 'max_id': maxId,
      },
    );

    final response = await _sendAuthenticatedGet(
      uri: uri,
      session: session,
      referer: _buildReferer(session),
    );

    return InstagramParser.parseRelationshipPage(response.body);
  }

  Future<InstagramRelationshipPage> fetchFollowing({String? maxId}) async {
    final session = await _requireSession();
    final uri = Uri.https(
      'www.instagram.com',
      '/api/v1/friendships/${session.instagramUserId}/following/',
      <String, String>{
        'count': '12',
        if (maxId != null && maxId.isNotEmpty) 'max_id': maxId,
      },
    );

    final response = await _sendAuthenticatedGet(
      uri: uri,
      session: session,
      referer: _buildReferer(session),
    );

    return InstagramParser.parseRelationshipPage(response.body);
  }

  Future<InstagramSession> _requireSession() async {
    final session = await _sessionStorage.readSession();
    if (session == null || !session.hasRequiredCookies) {
      throw const AppException(
        AppExceptionType.missingSession,
        'The stored Instagram session is missing required cookies.',
      );
    }

    return session;
  }

  Future<_InstagramResponse> _sendAuthenticatedGet({
    required Uri uri,
    required InstagramSession session,
    required String referer,
  }) async {
    http.Response response;

    try {
      response = await _httpClient
          .get(uri, headers: _buildHeaders(session, referer: referer))
          .timeout(_config.timeout);
    } on TimeoutException catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.networkTimeout,
        'The Instagram request timed out.',
        cause: error,
        stackTrace: stackTrace,
      );
    } on SocketException catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.networkTimeout,
        'The Instagram request failed because the network was unavailable.',
        cause: error,
        stackTrace: stackTrace,
      );
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.unknown,
        'The Instagram request failed unexpectedly.',
        cause: error,
        stackTrace: stackTrace,
      );
    }

    final updatedSession = await _updateSessionFromResponse(session, response.headers);
    _throwIfRequestFailed(response.statusCode);

    return _InstagramResponse(response: response, session: updatedSession);
  }

  Map<String, String> _buildHeaders(
    InstagramSession session, {
    required String referer,
  }) {
    return <String, String>{
      'Accept': '*/*',
      'Accept-Language': 'vi,en-US;q=0.8,en;q=0.7',
      'User-Agent': _config.userAgent,
      'Referer': referer,
      'X-CSRFToken': session.csrfToken ?? '',
      'X-IG-App-ID': _config.webAppId,
      'X-Requested-With': 'XMLHttpRequest',
      'Cookie': session.serializedCookieHeader,
      if (session.xIgWwwClaim != null && session.xIgWwwClaim!.isNotEmpty)
        'X-IG-WWW-Claim': session.xIgWwwClaim!,
      if (session.xWebSessionId != null && session.xWebSessionId!.isNotEmpty)
        'X-Web-Session-ID': session.xWebSessionId!,
    };
  }

  Future<InstagramSession> _updateSessionFromResponse(
    InstagramSession session,
    Map<String, String> headers,
  ) async {
    final updatedCookies = Map<String, String>.from(session.cookies);
    final setCookieHeader = headers['set-cookie'];
    var cookiesChanged = false;

    if (setCookieHeader != null && setCookieHeader.isNotEmpty) {
      for (final cookieName in updatedCookies.keys) {
        final match = RegExp('\\b$cookieName=([^;]+)', caseSensitive: false)
            .firstMatch(setCookieHeader);
        if (match == null) {
          continue;
        }

        final newValue = match.group(1);
        if (newValue == null || newValue.isEmpty) {
          continue;
        }

        if (updatedCookies[cookieName] != newValue) {
          updatedCookies[cookieName] = newValue;
          cookiesChanged = true;
        }
      }
    }

    final updatedSession = session.copyWith(
      cookies: updatedCookies,
      xIgWwwClaim: headers['x-ig-set-www-claim'] ?? session.xIgWwwClaim,
      xWebSessionId: headers['x-web-session-id'] ?? session.xWebSessionId,
    );

    final claimsChanged = updatedSession.xIgWwwClaim != session.xIgWwwClaim ||
        updatedSession.xWebSessionId != session.xWebSessionId;

    if (cookiesChanged || claimsChanged) {
      await _sessionStorage.saveSession(updatedSession);
    }

    return updatedSession;
  }

  void _throwIfRequestFailed(int statusCode) {
    if (statusCode == 401) {
      throw const AppException(
        AppExceptionType.sessionExpired,
        'Instagram returned HTTP 401 for the current session.',
      );
    }

    if (statusCode == 403) {
      throw const AppException(
        AppExceptionType.sessionExpired,
        'Instagram returned HTTP 403 for the current session.',
      );
    }

    if (statusCode == 429) {
      throw const AppException(
        AppExceptionType.rateLimited,
        'Instagram returned HTTP 429 for the current session.',
      );
    }

    if (statusCode >= 400) {
      throw AppException(
        AppExceptionType.unknown,
        'Instagram returned HTTP $statusCode.',
      );
    }
  }

  String _buildReferer(InstagramSession session) {
    final username = session.username;
    if (username == null || username.isEmpty) {
      return 'https://www.instagram.com/';
    }

    return 'https://www.instagram.com/$username/';
  }
}

class _InstagramResponse {
  const _InstagramResponse({
    required this.response,
    required this.session,
  });

  final http.Response response;
  final InstagramSession session;

  String get body => response.body;
}
