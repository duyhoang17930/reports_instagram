import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:reports_instagram/core/errors/app_exception.dart';
import 'package:reports_instagram/core/storage/instagram_session_storage.dart';
import 'package:reports_instagram/features/instagram/instagram_client.dart';
import 'package:reports_instagram/features/instagram/instagram_config.dart';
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

  test('sends the configured user agent for session validation', () async {
    const configuredUserAgent = 'Test Instagram UA';
    Map<String, String>? capturedHeaders;

    final client = InstagramClient(
      sessionStorage: sessionStore,
      httpClient: _FakeHttpClient(
        handler: (uri, headers) async {
          capturedHeaders = headers;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'status': 'ok',
              'user': <String, dynamic>{'pk': '42', 'username': 'demo_account'},
            }),
            200,
          );
        },
      ),
      config: const InstagramClientConfig(userAgent: configuredUserAgent),
    );

    await client.validateSession();

    expect(capturedHeaders?['User-Agent'], configuredUserAgent);
  });

  test('sends captured browser identity headers when available', () async {
    Map<String, String>? capturedHeaders;
    sessionStore.session = sessionStore.session!.copyWith(
      browserUserAgent: 'WebView UA',
      secChUa: '"Chromium";v="126"',
      secChUaMobile: '?1',
      secChUaPlatform: '"Android"',
      xIgWwwClaim: 'claim-token',
      xWebSessionId: 'web-session-id',
    );

    final client = InstagramClient(
      sessionStorage: sessionStore,
      httpClient: _FakeHttpClient(
        handler: (uri, headers) async {
          capturedHeaders = headers;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'status': 'ok',
              'user': <String, dynamic>{'pk': '42', 'username': 'demo_account'},
            }),
            200,
          );
        },
      ),
      config: const InstagramClientConfig(userAgent: 'Configured fallback UA'),
    );

    await client.validateSession();

    expect(capturedHeaders?['User-Agent'], 'WebView UA');
    expect(capturedHeaders?['Sec-CH-UA'], '"Chromium";v="126"');
    expect(capturedHeaders?['Sec-CH-UA-Mobile'], '?1');
    expect(capturedHeaders?['Sec-CH-UA-Platform'], '"Android"');
    expect(capturedHeaders?['X-IG-WWW-Claim'], 'claim-token');
    expect(capturedHeaders?['X-Web-Session-ID'], 'web-session-id');
    expect(capturedHeaders?['Origin'], 'https://www.instagram.com');
    expect(capturedHeaders?['Sec-Fetch-Mode'], 'cors');
    expect(capturedHeaders?['Sec-Fetch-Site'], 'same-origin');
  });

  test('validates a captured session through the browser transport', () async {
    final client = InstagramClient(sessionStorage: sessionStore);

    final result = await client.validateCapturedSessionInBrowser(
      sessionStore.session!,
      executeGet: (uri) async {
        expect(uri.path, '/api/v1/accounts/current_user/');
        expect(uri.queryParameters['edit'], 'true');

        return InstagramTransportResponse(
          statusCode: 200,
          body: jsonEncode(<String, dynamic>{
            'status': 'ok',
            'user': <String, dynamic>{
              'pk': '42',
              'username': 'browser_account',
              'profile_pic_url': 'https://example.com/browser-avatar.jpg',
            },
          }),
          headers: const <String, String>{
            'x-ig-set-www-claim': 'browser-claim',
            'x-web-session-id': 'browser-web-session',
          },
          cookies: const <String, String>{
            'sessionid': 'browser-session',
            'csrftoken': 'browser-csrf',
            'ds_user_id': '42',
          },
        );
      },
    );

    expect(result.isValid, isTrue);
    expect(result.session?.username, 'browser_account');
    expect(
      result.session?.profilePictureUrl,
      'https://example.com/browser-avatar.jpg',
    );
    expect(result.session?.xIgWwwClaim, 'browser-claim');
    expect(result.session?.xWebSessionId, 'browser-web-session');
    expect(result.session?.sessionId, 'browser-session');
    expect(sessionStore.session?.username, 'demo_account');
  });

  test('treats browser-backed HTTP 401 as an expired session', () async {
    final client = InstagramClient(sessionStorage: sessionStore);

    expect(
      () => client.validateCapturedSessionInBrowser(
        sessionStore.session!,
        executeGet: (uri) async => const InstagramTransportResponse(
          statusCode: 401,
          body: '{}',
          cookies: <String, String>{
            'sessionid': 'session',
            'csrftoken': 'csrf',
            'ds_user_id': '42',
          },
        ),
      ),
      throwsA(
        isA<AppException>().having(
          (error) => error.type,
          'type',
          AppExceptionType.sessionExpired,
        ),
      ),
    );
  });

  test('treats browser-backed HTTP 429 as a rate-limit response', () async {
    final client = InstagramClient(sessionStorage: sessionStore);

    expect(
      () => client.validateCapturedSessionInBrowser(
        sessionStore.session!,
        executeGet: (uri) async => const InstagramTransportResponse(
          statusCode: 429,
          body: '{}',
          cookies: <String, String>{
            'sessionid': 'session',
            'csrftoken': 'csrf',
            'ds_user_id': '42',
          },
        ),
      ),
      throwsA(
        isA<AppException>().having(
          (error) => error.type,
          'type',
          AppExceptionType.rateLimited,
        ),
      ),
    );
  });

  test('validates the stored session through the browser transport', () async {
    final client = InstagramClient(sessionStorage: sessionStore);

    final result = await client.validateSessionInBrowser(
      executeGet: (uri) async {
        expect(uri.path, '/api/v1/accounts/current_user/');
        expect(uri.queryParameters['edit'], 'true');

        return const InstagramTransportResponse(
          statusCode: 200,
          body:
              '{"status":"ok","user":{"pk":"42","username":"stored_browser_account"}}',
          headers: <String, String>{
            'x-ig-set-www-claim': 'stored-browser-claim',
            'x-web-session-id': 'stored-browser-session-id',
          },
          cookies: <String, String>{
            'sessionid': 'stored-browser-session',
            'csrftoken': 'stored-browser-csrf',
            'ds_user_id': '42',
          },
        );
      },
    );

    expect(result.isValid, isTrue);
    expect(result.session?.username, 'stored_browser_account');
    expect(sessionStore.session?.username, 'stored_browser_account');
    expect(sessionStore.session?.xIgWwwClaim, 'stored-browser-claim');
    expect(sessionStore.session?.xWebSessionId, 'stored-browser-session-id');
    expect(sessionStore.session?.sessionId, 'stored-browser-session');
  });

  test('fetches followers through the browser transport', () async {
    final client = InstagramClient(sessionStorage: sessionStore);

    final page = await client.fetchFollowersInBrowser(
      executeGet: (uri) async {
        expect(uri.path, '/api/v1/friendships/42/followers/');
        expect(uri.queryParameters['count'], '12');
        expect(uri.queryParameters['search_surface'], 'follow_list_page');

        return const InstagramTransportResponse(
          statusCode: 200,
          body:
              '{"users":[{"pk":"7","username":"fan_account","full_name":"Fan Account","profile_pic_url":"https://example.com/fan.jpg","is_private":false,"is_verified":true}],"has_more":false}',
          headers: <String, String>{'x-ig-set-www-claim': 'followers-claim'},
          cookies: <String, String>{
            'sessionid': 'followers-session',
            'csrftoken': 'followers-csrf',
            'ds_user_id': '42',
          },
        );
      },
    );

    expect(page.users, hasLength(1));
    expect(page.users.single.username, 'fan_account');
    expect(page.users.single.isVerified, isTrue);
    expect(sessionStore.session?.sessionId, 'followers-session');
    expect(sessionStore.session?.xIgWwwClaim, 'followers-claim');
  });

  test(
    'treats browser-backed relationship HTTP 429 as a rate-limit response',
    () async {
      final client = InstagramClient(sessionStorage: sessionStore);

      expect(
        () => client.fetchFollowingInBrowser(
          executeGet: (uri) async => const InstagramTransportResponse(
            statusCode: 429,
            body: '{}',
            cookies: <String, String>{
              'sessionid': 'session',
              'csrftoken': 'csrf',
              'ds_user_id': '42',
            },
          ),
        ),
        throwsA(
          isA<AppException>().having(
            (error) => error.type,
            'type',
            AppExceptionType.rateLimited,
          ),
        ),
      );
    },
  );

  test(
    'includes redacted diagnostics for browser-backed HTTP 400 responses',
    () async {
      final client = InstagramClient(sessionStorage: sessionStore);

      expect(
        () => client.validateCapturedSessionInBrowser(
          sessionStore.session!,
          executeGet: (uri) async => const InstagramTransportResponse(
            statusCode: 400,
            body: '<html>sessionid=secret-session-value</html>',
            cookies: <String, String>{
              'sessionid': 'session',
              'csrftoken': 'csrf',
              'ds_user_id': '42',
            },
          ),
        ),
        throwsA(
          isA<AppException>()
              .having(
                (error) => error.type,
                'type',
                AppExceptionType.badRequest,
              )
              .having(
                (error) => error.message,
                'message',
                allOf(
                  contains('Failing URL:'),
                  contains('Configured User-Agent:'),
                  contains('Session browser User-Agent:'),
                  contains('sessionid present: true'),
                  contains('csrftoken present: true'),
                  contains('ds_user_id present: true'),
                  isNot(contains('secret-session-value')),
                ),
              ),
        ),
      );
    },
  );

  test('sends the configured user agent for relationship requests', () async {
    const configuredUserAgent = 'Test Instagram UA';
    final capturedUserAgents = <String>[];

    final client = InstagramClient(
      sessionStorage: sessionStore,
      httpClient: _FakeHttpClient(
        handler: (uri, headers) async {
          capturedUserAgents.add(headers['User-Agent'] ?? '');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'users': <Map<String, dynamic>>[],
              'has_more': false,
            }),
            200,
          );
        },
      ),
      config: const InstagramClientConfig(userAgent: configuredUserAgent),
    );

    await client.fetchFollowers();
    await client.fetchFollowing();

    expect(capturedUserAgents, <String>[
      configuredUserAgent,
      configuredUserAgent,
    ]);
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

  test('includes redacted diagnostics for HTTP 400 responses', () async {
    final client = InstagramClient(
      sessionStorage: sessionStore,
      httpClient: _FakeHttpClient(
        handler: (uri, headers) async =>
            http.Response('<html>sessionid=secret-session-value</html>', 400),
      ),
    );

    expect(
      client.fetchFollowers,
      throwsA(
        isA<AppException>()
            .having((error) => error.type, 'type', AppExceptionType.badRequest)
            .having(
              (error) => error.message,
              'message',
              allOf(
                contains('Failing URL:'),
                contains('Configured User-Agent:'),
                contains('Session browser User-Agent:'),
                contains('sessionid present: true'),
                contains('csrftoken present: true'),
                contains('ds_user_id present: true'),
                isNot(contains('secret-session-value')),
              ),
            ),
      ),
    );
  });

  test('stores claim headers returned by Instagram responses', () async {
    final client = InstagramClient(
      sessionStorage: sessionStore,
      httpClient: _FakeHttpClient(
        handler: (uri, headers) async => http.Response(
          jsonEncode(<String, dynamic>{
            'status': 'ok',
            'user': <String, dynamic>{'pk': '42', 'username': 'demo_account'},
          }),
          200,
          headers: <String, String>{
            'x-ig-set-www-claim': 'updated-claim',
            'x-web-session-id': 'updated-web-session-id',
          },
        ),
      ),
    );

    final result = await client.validateSession();

    expect(result.session?.xIgWwwClaim, 'updated-claim');
    expect(result.session?.xWebSessionId, 'updated-web-session-id');
    expect(sessionStore.session?.xIgWwwClaim, 'updated-claim');
    expect(sessionStore.session?.xWebSessionId, 'updated-web-session-id');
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
    expect(
      sessionStore.session?.profilePictureUrl,
      'https://example.com/avatar.jpg',
    );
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

  @override
  Future<List<InstagramSession>> readAccounts() async {
    return session != null ? [session!] : [];
  }

  @override
  Future<void> saveAccount(InstagramSession session) async {
    this.session = session;
  }

  @override
  Future<void> removeAccount(String username) async {
    session = null;
  }

  @override
  Future<void> setActiveAccount(String username) async {}

  @override
  Future<String?> getActiveUsername() async {
    return session?.username;
  }

  @override
  Future<void> clearAllAccounts() async {
    session = null;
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
