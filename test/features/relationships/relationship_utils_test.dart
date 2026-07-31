import 'package:flutter_test/flutter_test.dart';
import 'package:reports_instagram/features/instagram/instagram_models.dart';
import 'package:reports_instagram/features/relationships/relationship_models.dart';
import 'package:reports_instagram/features/relationships/relationship_utils.dart';

void main() {
  InstagramRelationshipUser user(
    String id,
    String username, {
    String? fullName,
  }) {
    return InstagramRelationshipUser(
      instagramUserId: id,
      username: username,
      fullName: fullName,
      profilePictureUrl: null,
      isPrivate: false,
      isVerified: false,
    );
  }

  test('deduplicates users by instagram user id', () {
    final users = <InstagramRelationshipUser>[
      user('1', 'alice'),
      user('1', 'alice_renamed'),
      user('2', 'bob'),
    ];

    final result = deduplicateUsers(users);

    expect(result.length, 2);
    expect(result.first.username, 'alice');
    expect(result.last.username, 'bob');
  });

  test('calculates mutual accounts', () {
    final followers = <InstagramRelationshipUser>[
      user('1', 'alice'),
      user('2', 'bob'),
    ];
    final following = <InstagramRelationshipUser>[
      user('2', 'bob'),
      user('3', 'charlie'),
    ];

    final result = calculateMutual(
      followers: followers,
      following: following,
    );

    expect(result.map((item) => item.instagramUserId), <String>['2']);
  });

  test('calculates accounts not following back', () {
    final followers = <InstagramRelationshipUser>[
      user('1', 'alice'),
      user('2', 'bob'),
    ];
    final following = <InstagramRelationshipUser>[
      user('2', 'bob'),
      user('3', 'charlie'),
    ];

    final result = calculateNotFollowingBack(
      followers: followers,
      following: following,
    );

    expect(result.map((item) => item.instagramUserId), <String>['3']);
  });

  test('calculates fans', () {
    final followers = <InstagramRelationshipUser>[
      user('1', 'alice'),
      user('2', 'bob'),
    ];
    final following = <InstagramRelationshipUser>[
      user('2', 'bob'),
      user('3', 'charlie'),
    ];

    final result = calculateFans(
      followers: followers,
      following: following,
    );

    expect(result.map((item) => item.instagramUserId), <String>['1']);
  });

  test('builds a full relationship report from a snapshot', () {
    final snapshot = InstagramRelationshipSnapshot(
      accountInstagramUserId: '42',
      username: 'demo_account',
      followers: <InstagramRelationshipUser>[
        user('1', 'alice'),
        user('2', 'bob'),
      ],
      following: <InstagramRelationshipUser>[
        user('2', 'bob'),
        user('3', 'charlie'),
      ],
      createdAt: DateTime.utc(2026, 1, 1).toIso8601String(),
    );

    final report = buildRelationshipReport(snapshot);

    expect(report.followers.length, 2);
    expect(report.following.length, 2);
    expect(report.mutual.length, 1);
    expect(report.notFollowingBack.length, 1);
    expect(report.fans.length, 1);
  });
}
