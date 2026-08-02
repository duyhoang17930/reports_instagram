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

  InstagramRelationshipSnapshot snapshot({
    required String createdAt,
    required List<InstagramRelationshipUser> followers,
    required List<InstagramRelationshipUser> following,
  }) {
    return InstagramRelationshipSnapshot(
      accountInstagramUserId: '42',
      username: 'demo_account',
      followers: followers,
      following: following,
      createdAt: createdAt,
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

    final result = calculateMutual(followers: followers, following: following);

    expect(result.map((item) => item.instagramUserId).toList(), <String>['2']);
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

    expect(result.map((item) => item.instagramUserId).toList(), <String>['3']);
  });

  test('calculates accounts you do not follow back', () {
    final followers = <InstagramRelationshipUser>[
      user('1', 'alice'),
      user('2', 'bob'),
    ];
    final following = <InstagramRelationshipUser>[
      user('2', 'bob'),
      user('3', 'charlie'),
    ];

    final result = calculateFans(followers: followers, following: following);

    expect(result.map((item) => item.instagramUserId).toList(), <String>['1']);
  });

  test(
    'calculates new and lost followers and following across two snapshots',
    () {
      final previousSnapshot = snapshot(
        createdAt: DateTime.utc(2026, 1, 1).toIso8601String(),
        followers: <InstagramRelationshipUser>[
          user('1', 'alice'),
          user('2', 'bob'),
        ],
        following: <InstagramRelationshipUser>[
          user('10', 'zane'),
          user('11', 'yuki'),
        ],
      );
      final latestSnapshot = snapshot(
        createdAt: DateTime.utc(2026, 1, 2).toIso8601String(),
        followers: <InstagramRelationshipUser>[
          user('2', 'bob'),
          user('3', 'charlie'),
        ],
        following: <InstagramRelationshipUser>[
          user('11', 'yuki'),
          user('12', 'dana'),
        ],
      );

      final historyReport = buildRelationshipHistoryReport(
        latestSnapshot: latestSnapshot,
        previousSnapshot: previousSnapshot,
      );

      expect(historyReport.hasPreviousSnapshot, isTrue);
      expect(
        historyReport.newFollowers.map((item) => item.instagramUserId).toList(),
        <String>['3'],
      );
      expect(
        historyReport.lostFollowers
            .map((item) => item.instagramUserId)
            .toList(),
        <String>['1'],
      );
      expect(
        historyReport.newFollowing.map((item) => item.instagramUserId).toList(),
        <String>['12'],
      );
      expect(
        historyReport.lostFollowing
            .map((item) => item.instagramUserId)
            .toList(),
        <String>['10'],
      );
    },
  );

  test(
    'returns an unavailable history comparison when no previous snapshot exists',
    () {
      final latestSnapshot = snapshot(
        createdAt: DateTime.utc(2026, 1, 2).toIso8601String(),
        followers: <InstagramRelationshipUser>[
          user('2', 'bob'),
          user('3', 'charlie'),
        ],
        following: <InstagramRelationshipUser>[
          user('11', 'yuki'),
          user('12', 'dana'),
        ],
      );

      final historyReport = buildRelationshipHistoryReport(
        latestSnapshot: latestSnapshot,
      );

      expect(historyReport.hasPreviousSnapshot, isFalse);
      expect(historyReport.previousSnapshotCreatedAt, isNull);
      expect(historyReport.newFollowers, isEmpty);
      expect(historyReport.lostFollowers, isEmpty);
      expect(historyReport.newFollowing, isEmpty);
      expect(historyReport.lostFollowing, isEmpty);
    },
  );

  test('builds a full relationship report from a snapshot', () {
    final currentSnapshot = snapshot(
      createdAt: DateTime.utc(2026, 1, 1).toIso8601String(),
      followers: <InstagramRelationshipUser>[
        user('1', 'alice'),
        user('2', 'bob'),
      ],
      following: <InstagramRelationshipUser>[
        user('2', 'bob'),
        user('3', 'charlie'),
      ],
    );

    final report = buildRelationshipReport(currentSnapshot);

    expect(report.followers.length, 2);
    expect(report.following.length, 2);
    expect(report.mutual.length, 1);
    expect(report.notFollowingBack.length, 1);
    expect(report.fans.length, 1);
  });
}
