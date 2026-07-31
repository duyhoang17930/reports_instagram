import 'package:flutter_test/flutter_test.dart';
import 'package:reports_instagram/core/errors/app_exception.dart';
import 'package:reports_instagram/features/instagram/instagram_models.dart';
import 'package:reports_instagram/features/instagram/instagram_parser.dart';

void main() {
  test('normalizes follower users from the Instagram response', () {
    final page = InstagramParser.parseRelationshipPage('''
      {
        "users": [
          {
            "pk": "101",
            "username": "alice",
            "full_name": "Alice Doe",
            "profile_pic_url": "https://example.com/alice.jpg",
            "is_private": false,
            "is_verified": true
          }
        ],
        "next_max_id": "cursor_followers_1",
        "big_list": true
      }
    ''');

    expect(page.users, hasLength(1));
    expect(page.users.first.instagramUserId, '101');
    expect(page.users.first.username, 'alice');
    expect(page.users.first.fullName, 'Alice Doe');
    expect(page.users.first.isVerified, isTrue);
    expect(page.nextMaxId, 'cursor_followers_1');
    expect(page.hasMore, isTrue);
  });

  test('normalizes following users from the Instagram response', () {
    final page = InstagramParser.parseRelationshipPage('''
      {
        "users": [
          {
            "pk_id": "202",
            "username": "bob",
            "full_name": "Bob Smith",
            "profile_pic_url": "https://example.com/bob.jpg",
            "is_private": true,
            "is_verified": false
          }
        ],
        "next_max_id_v2": "cursor_following_1",
        "has_more": true
      }
    ''');

    expect(page.users, hasLength(1));
    expect(page.users.first.instagramUserId, '202');
    expect(page.users.first.username, 'bob');
    expect(page.users.first.isPrivate, isTrue);
    expect(page.nextMaxId, 'cursor_following_1');
    expect(page.hasMore, isTrue);
  });

  test('extracts pagination cursor from alternate response fields', () {
    final cursor = InstagramParser.extractNextMaxId(<String, dynamic>{
      'page_info': <String, dynamic>{
        'end_cursor': 'cursor_from_page_info',
      },
    });

    expect(cursor, 'cursor_from_page_info');
  });

  test('throws a malformed-json error for invalid JSON payloads', () {
    expect(
      () => InstagramParser.parseRelationshipPage('{not-json'),
      throwsA(
        isA<AppException>().having(
          (error) => error.type,
          'type',
          AppExceptionType.malformedJson,
        ),
      ),
    );
  });

  test('throws an unexpected-html error for HTML payloads', () {
    expect(
      () => InstagramParser.parseRelationshipPage('<html><body>Login</body></html>'),
      throwsA(
        isA<AppException>().having(
          (error) => error.type,
          'type',
          AppExceptionType.unexpectedHtml,
        ),
      ),
    );
  });

  test('parses a valid session validation response', () {
    final session = InstagramSession(
      cookies: <String, String>{
        'sessionid': 'session',
        'csrftoken': 'csrf',
        'ds_user_id': '42',
      },
      instagramUserId: '42',
    );

    final result = InstagramParser.parseValidationResponse('''
      {
        "status": "ok",
        "user": {
          "pk": "42",
          "username": "demo_account",
          "profile_pic_url": "https://example.com/avatar.jpg"
        }
      }
    ''', session);

    expect(result.status, InstagramSessionStatus.valid);
    expect(result.session?.username, 'demo_account');
    expect(result.session?.profilePictureUrl, 'https://example.com/avatar.jpg');
  });
}
