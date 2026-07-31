import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:reports_instagram/core/errors/app_exception.dart';
import 'package:reports_instagram/core/storage/instagram_session_storage.dart';
import 'package:reports_instagram/features/instagram/instagram_client.dart';
import 'package:reports_instagram/features/instagram/instagram_models.dart';

void main() {
  late _FakeSessionStore sessionStore;

  setUp(() {
    sessionStore = _FakeSessionStore(
      InstagramSession(
        cookies: <String, String>{
          'sessionid': 'session',
          'csrftoken': 'csrf',
          'ds_user_id': '42',
        },
        instagramUserId: '42',
        username: 'demo_account',
      ),
    );
  });

  test('treats HTTP 401 as an expired session', () async {
    final client = InstagramClient(
      sessionStorage: sessionStore,
      httpClient: _FakeHttpClient(
        handler: (uri, headers) async => http.Response('{}', 401),
      ),
    );

    expect(
      client.fetchFollowers,
      throwsA(
        isA<AppException>().having(
          (error) => error.type,
          'type',
          AppExceptionType.sessionExpired,
        ),
      ),
    );
  });

  test('treats HTTP 429 as a rate-limit response', () async {
    final client = InstagramClient(
      sessionStorage: sessionStore,
      httpClient: _FakeHttpClient(
        handler: (uri, headers) async => http.Response('{}', 429),
      ),
    );

    expect(
      client.fetchFollowing,
      throwsA(
        isA<AppException>().having(
          (error) => error.type,
          'type',
          AppExceptionType.rateLimited,
        ),
      ),
    );
  });

  test('validates a session and updates stored profile data', () async {
    final client = InstagramClient(
      sessionStorage: sessionStore,
      httpClient: _FakeHttpClient(
        handler: (uri, headers) async => http.Response(
          jsonEncode(<String, dynamic>{
            'status': 'ok',
            'user': <String, dynamic>{
              'pk': '42',
              'username': 'demo_account',
              'profile_pic_url': 'https://example.com/avatar.jpg',
            },
          }),
          200,
        ),
      ),
    );

    final result = await client.validateSession();

    expect(result.isValid, isTrue);
    expect(result.session?.username, 'demo_account');
    expect(sessionStore.session?.profilePictureUrl, 'https://example.com/avatar.jpg');
  });
}

class _FakeSessionStore implements InstagramSessionStore {
  _FakeSessionStore(this.session);

  InstagramSession? session;

  @override
  Future<void> clearSession() async {
    session = null;
  }

  @override
  Future<InstagramSession?> readSession() async => session;

  @override
  Future<void> saveSession(InstagramSession session) async {
    this.session = session;
  }
}

class _FakeHttpClient extends http.BaseClient {
  _FakeHttpClient({required this.handler});

  final Future<http.Response> Function(Uri uri, Map<String, String> headers)
      handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await handler(request.url, request.headers);

    return http.StreamedResponse(
      Stream<List<int>>.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
      reasonPhrase: response.reasonPhrase,
      request: request,
    );
  }
}
