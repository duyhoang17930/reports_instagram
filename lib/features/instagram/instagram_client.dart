import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../core/errors/app_exception.dart';
import '../../core/logging/redactor.dart';
import '../../core/storage/instagram_session_storage.dart';
import 'instagram_config.dart';
import 'instagram_models.dart';
import 'instagram_parser.dart';

typedef InstagramBrowserRequestExecutor =
    Future<InstagramTransportResponse> Function(Uri uri);

class InstagramTransportResponse {
  const InstagramTransportResponse({
    required this.statusCode,
    required this.body,
    this.headers = const <String, String>{},
    this.cookies,
  });

  final int statusCode;
  final String body;
  final Map<String, String> headers;
  final Map<String, String>? cookies;
}

class InstagramClient {
  InstagramClient({
    required InstagramSessionStore sessionStorage,
    http.Client? httpClient,
    InstagramClientConfig config = const InstagramClientConfig(),
  }) : _sessionStorage = sessionStorage,
       _httpClient = httpClient ?? http.Client(),
       _config = config;

  final InstagramSessionStore _sessionStorage;
  final http.Client _httpClient;
  final InstagramClientConfig _config;

  Future<InstagramSessionValidationResult> validateSession() async {
    final session = await _requireSession();
    final validation = await validateCapturedSession(session);

    if (validation.session != null) {
      await _sessionStorage.saveSession(validation.session!);
    }

    return validation;
  }

  Future<InstagramSessionValidationResult> validateSessionInBrowser({
    required InstagramBrowserRequestExecutor executeGet,
  }) async {
    final session = await _requireSession();
    final validation = await validateCapturedSessionInBrowser(
      session,
      executeGet: executeGet,
    );

    if (validation.session != null) {
      await _sessionStorage.saveSession(validation.session!);
    }

    return validation;
  }

  Future<InstagramSessionValidationResult> validateCapturedSession(
    InstagramSession session,
  ) async {
    final completeSession = _ensureCompleteSession(session);
    final uri = _buildValidationUri();

    final response = await _sendAuthenticatedGet(
      uri: uri,
      session: completeSession,
      referer: 'https://www.instagram.com/',
      persistSessionUpdates: false,
    );

    return _parseValidationResponse(response);
  }

  Future<InstagramSessionValidationResult> validateCapturedSessionInBrowser(
    InstagramSession session, {
    required InstagramBrowserRequestExecutor executeGet,
  }) async {
    final completeSession = _ensureCompleteSession(session);
    final uri = _buildValidationUri();

    InstagramTransportResponse transportResponse;
    try {
      transportResponse = await executeGet(uri);
    } on AppException {
      rethrow;
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.unknown,
        'The Instagram validation request failed inside the WebView.',
        cause: error,
        stackTrace: stackTrace,
      );
    }

    final updatedSession = await _updateSessionFromTransportResponse(
      completeSession,
      transportResponse,
      persistSessionUpdates: false,
    );
    _throwIfRequestFailed(transportResponse, updatedSession, uri);

    return _parseValidationResponse(
      _InstagramResponse(response: transportResponse, session: updatedSession),
    );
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

  Future<InstagramRelationshipPage> fetchFollowersInBrowser({
    String? maxId,
    required InstagramBrowserRequestExecutor executeGet,
  }) async {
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

    return _fetchRelationshipPageInBrowser(
      session: session,
      uri: uri,
      executeGet: executeGet,
    );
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

  Future<InstagramRelationshipPage> fetchFollowingInBrowser({
    String? maxId,
    required InstagramBrowserRequestExecutor executeGet,
  }) async {
    final session = await _requireSession();
    final uri = Uri.https(
      'www.instagram.com',
      '/api/v1/friendships/${session.instagramUserId}/following/',
      <String, String>{
        'count': '12',
        if (maxId != null && maxId.isNotEmpty) 'max_id': maxId,
      },
    );

    return _fetchRelationshipPageInBrowser(
      session: session,
      uri: uri,
      executeGet: executeGet,
    );
  }

  Future<InstagramSession> _requireSession() async {
    final session = await _sessionStorage.readSession();
    if (session == null) {
      throw const AppException(
        AppExceptionType.missingSession,
        'The stored Instagram session is missing. Please sign in again.',
      );
    }

    return _ensureCompleteSession(session);
  }

  InstagramSession _ensureCompleteSession(InstagramSession session) {
    if (session.hasRequiredCookies) {
      return session;
    }

    throw AppException(
      AppExceptionType.missingSession,
      'Instagram session is incomplete. ${session.requiredCookiePresenceSummary}',
    );
  }

  Uri _buildValidationUri() {
    return Uri.https(
      'www.instagram.com',
      '/api/v1/accounts/current_user/',
      <String, String>{'edit': 'true'},
    );
  }

  InstagramSessionValidationResult _parseValidationResponse(
    _InstagramResponse response,
  ) {
    return InstagramParser.parseValidationResponse(
      response.body,
      response.session,
    );
  }

  Future<InstagramRelationshipPage> _fetchRelationshipPageInBrowser({
    required InstagramSession session,
    required Uri uri,
    required InstagramBrowserRequestExecutor executeGet,
  }) async {
    InstagramTransportResponse transportResponse;
    try {
      transportResponse = await executeGet(uri);
    } on AppException {
      rethrow;
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.unknown,
        'The Instagram request failed inside the WebView.',
        cause: error,
        stackTrace: stackTrace,
      );
    }

    final updatedSession = await _updateSessionFromTransportResponse(
      session,
      transportResponse,
      persistSessionUpdates: true,
    );
    _throwIfRequestFailed(transportResponse, updatedSession, uri);

    return InstagramParser.parseRelationshipPage(transportResponse.body);
  }

  Future<_InstagramResponse> _sendAuthenticatedGet({
    required Uri uri,
    required InstagramSession session,
    required String referer,
    bool persistSessionUpdates = true,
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

    final transportResponse = _toTransportResponse(response);
    final updatedSession = await _updateSessionFromTransportResponse(
      session,
      transportResponse,
      persistSessionUpdates: persistSessionUpdates,
    );
    _throwIfRequestFailed(transportResponse, updatedSession, uri);

    return _InstagramResponse(
      response: transportResponse,
      session: updatedSession,
    );
  }

  Map<String, String> _buildHeaders(
    InstagramSession session, {
    required String referer,
  }) {
    final headers = <String, String>{
      'Accept': '*/*',
      'Accept-Language': 'vi,en-US;q=0.8,en;q=0.7',
      'User-Agent': session.browserUserAgent ?? _config.userAgent,
      'Referer': referer,
      'Origin': 'https://www.instagram.com',
      'Sec-Fetch-Dest': 'empty',
      'Sec-Fetch-Mode': 'cors',
      'Sec-Fetch-Site': 'same-origin',
      'X-CSRFToken': session.csrfToken ?? '',
      'X-IG-App-ID': _config.webAppId,
      'X-Requested-With': 'XMLHttpRequest',
      'Cookie': session.serializedCookieHeader,
    };

    if (session.secChUa != null && session.secChUa!.isNotEmpty) {
      headers['Sec-CH-UA'] = session.secChUa!;
    }
    if (session.secChUaMobile != null && session.secChUaMobile!.isNotEmpty) {
      headers['Sec-CH-UA-Mobile'] = session.secChUaMobile!;
    }
    if (session.secChUaPlatform != null &&
        session.secChUaPlatform!.isNotEmpty) {
      headers['Sec-CH-UA-Platform'] = session.secChUaPlatform!;
    }
    if (session.xIgWwwClaim != null && session.xIgWwwClaim!.isNotEmpty) {
      headers['X-IG-WWW-Claim'] = session.xIgWwwClaim!;
    }
    if (session.xWebSessionId != null && session.xWebSessionId!.isNotEmpty) {
      headers['X-Web-Session-ID'] = session.xWebSessionId!;
    }

    return headers;
  }

  Future<InstagramSession> _updateSessionFromTransportResponse(
    InstagramSession session,
    InstagramTransportResponse response, {
    required bool persistSessionUpdates,
  }) async {
    final headers = _normalizeHeaders(response.headers);
    final responseCookies = response.cookies == null
        ? null
        : Map<String, String>.from(response.cookies!);
    final updatedCookies =
        responseCookies ?? Map<String, String>.from(session.cookies);
    var cookiesChanged = false;
    var sessionMetadataChanged = false;

    if (responseCookies != null) {
      cookiesChanged = !mapEquals(session.cookies, responseCookies);
    } else {
      final setCookieHeader = headers['set-cookie'];
      if (setCookieHeader != null && setCookieHeader.isNotEmpty) {
        for (final cookieName in updatedCookies.keys.toList(growable: false)) {
          final match = RegExp(
            '\\b$cookieName=([^;]+)',
            caseSensitive: false,
          ).firstMatch(setCookieHeader);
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
    }

    final updatedClaim =
        headers['x-ig-set-www-claim'] ??
        headers['x-ig-www-claim'] ??
        session.xIgWwwClaim;
    final updatedWebSessionId =
        headers['x-web-session-id'] ?? session.xWebSessionId;

    if (updatedClaim != session.xIgWwwClaim ||
        updatedWebSessionId != session.xWebSessionId) {
      sessionMetadataChanged = true;
    }

    final updatedSession = session.copyWith(
      cookies: updatedCookies,
      xIgWwwClaim: updatedClaim,
      xWebSessionId: updatedWebSessionId,
    );

    if ((cookiesChanged || sessionMetadataChanged) && persistSessionUpdates) {
      await _sessionStorage.saveSession(updatedSession);
    }

    return updatedSession;
  }

  Map<String, String> _normalizeHeaders(Map<String, String> headers) {
    return headers.map((key, value) => MapEntry(key.toLowerCase(), value));
  }

  InstagramTransportResponse _toTransportResponse(http.Response response) {
    return InstagramTransportResponse(
      statusCode: response.statusCode,
      body: response.body,
      headers: response.headers,
    );
  }

  void _throwIfRequestFailed(
    InstagramTransportResponse response,
    InstagramSession session,
    Uri uri,
  ) {
    if (response.statusCode == 400) {
      final diagnostic = _buildBadRequestDiagnostic(response, session, uri);
      debugPrint(Redactor.redact(diagnostic));
      throw AppException(AppExceptionType.badRequest, diagnostic);
    }

    if (response.statusCode == 401) {
      throw const AppException(
        AppExceptionType.sessionExpired,
        'Instagram returned HTTP 401 for the current session.',
      );
    }

    if (response.statusCode == 403) {
      throw const AppException(
        AppExceptionType.sessionExpired,
        'Instagram returned HTTP 403 for the current session.',
      );
    }

    if (response.statusCode == 429) {
      throw const AppException(
        AppExceptionType.rateLimited,
        'Instagram returned HTTP 429 for the current session.',
      );
    }

    if (response.statusCode >= 400) {
      final message =
          'Instagram returned HTTP ${response.statusCode} for $uri.';
      debugPrint(message);
      throw AppException(AppExceptionType.unknown, message);
    }
  }

  String _buildBadRequestDiagnostic(
    InstagramTransportResponse response,
    InstagramSession session,
    Uri uri,
  ) {
    return [
      'Instagram HTTP 400 diagnostics',
      'Failing URL: $uri',
      'Response body preview: ${_buildBodyPreview(response.body)}',
      'Configured User-Agent: ${_config.userAgent}',
      'Session browser User-Agent: ${session.browserUserAgent ?? '(missing)'}',
      'Session Sec-CH-UA: ${session.secChUa ?? '(missing)'}',
      'Session Sec-CH-UA-Mobile: ${session.secChUaMobile ?? '(missing)'}',
      'Session Sec-CH-UA-Platform: ${session.secChUaPlatform ?? '(missing)'}',
      'sessionid present: ${session.hasSessionId}',
      'csrftoken present: ${session.hasCsrfToken}',
      'ds_user_id present: ${session.hasDsUserId}',
    ].join('\n');
  }

  String _buildBodyPreview(String body) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) {
      return '(empty response body)';
    }

    final preview = trimmed.length > 500
        ? '${trimmed.substring(0, 500)}…'
        : trimmed;
    return Redactor.redact(preview.replaceAll(RegExp(r'\s+'), ' '));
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
  const _InstagramResponse({required this.response, required this.session});

  final InstagramTransportResponse response;
  final InstagramSession session;

  String get body => response.body;
}
