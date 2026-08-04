import '../instagram/instagram_models.dart';

class InstagramRelationshipSnapshot {
  const InstagramRelationshipSnapshot({
    required this.accountInstagramUserId,
    required this.username,
    required this.followers,
    required this.following,
    required this.createdAt,
    this.followersGained = const [],
    this.followersLost = const [],
    this.restrictedAccounts = const [],
    this.unRestrictedAccounts = const [],
    this.deletedAccounts = const [],
    this.reactivatedAccounts = const [],
  });

  final String accountInstagramUserId;
  final String? username;
  final List<InstagramRelationshipUser> followers;
  final List<InstagramRelationshipUser> following;
  final String createdAt;
  final List<InstagramRelationshipUser> followersGained;
  final List<InstagramRelationshipUser> followersLost;
  final List<InstagramRelationshipUser> restrictedAccounts;
  final List<InstagramRelationshipUser> unRestrictedAccounts;
  final List<InstagramRelationshipUser> deletedAccounts;
  final List<InstagramRelationshipUser> reactivatedAccounts;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'accountInstagramUserId': accountInstagramUserId,
      'username': username,
      'followers': followers.map((user) => user.toJson()).toList(),
      'following': following.map((user) => user.toJson()).toList(),
      'createdAt': createdAt,
      'followersGained': followersGained.map((user) => user.toJson()).toList(),
      'followersLost': followersLost.map((user) => user.toJson()).toList(),
      'restrictedAccounts': restrictedAccounts.map((user) => user.toJson()).toList(),
      'unRestrictedAccounts': unRestrictedAccounts.map((user) => user.toJson()).toList(),
      'deletedAccounts': deletedAccounts.map((user) => user.toJson()).toList(),
      'reactivatedAccounts': reactivatedAccounts.map((user) => user.toJson()).toList(),
    };
  }

  factory InstagramRelationshipSnapshot.fromJson(Map<String, dynamic> json) {
    return InstagramRelationshipSnapshot(
      accountInstagramUserId: json['accountInstagramUserId']?.toString() ?? '',
      username: json['username']?.toString(),
      followers: _readUsers(json['followers']),
      following: _readUsers(json['following']),
      createdAt:
          json['createdAt']?.toString() ?? DateTime.now().toIso8601String(),
      followersGained: _readUsers(json['followersGained']),
      followersLost: _readUsers(json['followersLost']),
      restrictedAccounts: _readUsers(json['restrictedAccounts']),
      unRestrictedAccounts: _readUsers(json['unRestrictedAccounts']),
      deletedAccounts: _readUsers(json['deletedAccounts']),
      reactivatedAccounts: _readUsers(json['reactivatedAccounts']),
    );
  }

  static List<InstagramRelationshipUser> _readUsers(dynamic rawUsers) {
    if (rawUsers is! List) {
      return const <InstagramRelationshipUser>[];
    }

    return rawUsers
        .whereType<Map<dynamic, dynamic>>()
        .map(
          (user) => InstagramRelationshipUser.fromJson(
            Map<String, dynamic>.from(user),
          ),
        )
        .toList(growable: false);
  }
}

class InstagramRelationshipSnapshotHistory {
  const InstagramRelationshipSnapshotHistory({required this.snapshots});

  final List<InstagramRelationshipSnapshot> snapshots;

  InstagramRelationshipSnapshot? get latest =>
      snapshots.isEmpty ? null : snapshots.first;

  InstagramRelationshipSnapshot? get previous =>
      snapshots.length < 2 ? null : snapshots[1];

  bool get hasPrevious => previous != null;

  InstagramRelationshipSnapshotHistory push(
    InstagramRelationshipSnapshot snapshot, {
    int limit = 2,
  }) {
    final nextSnapshots = <InstagramRelationshipSnapshot>[snapshot];

    for (final existing in snapshots) {
      if (nextSnapshots.length >= limit) {
        break;
      }
      if (existing.createdAt == snapshot.createdAt) {
        continue;
      }
      nextSnapshots.add(existing);
    }

    return InstagramRelationshipSnapshotHistory(snapshots: nextSnapshots);
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'snapshots': snapshots.map((snapshot) => snapshot.toJson()).toList(),
    };
  }

  factory InstagramRelationshipSnapshotHistory.fromJson(
    Map<String, dynamic> json,
  ) {
    if (_looksLikeLegacySnapshot(json)) {
      return InstagramRelationshipSnapshotHistory(
        snapshots: <InstagramRelationshipSnapshot>[
          InstagramRelationshipSnapshot.fromJson(json),
        ],
      );
    }

    final rawSnapshots = json['snapshots'];
    if (rawSnapshots is! List) {
      return const InstagramRelationshipSnapshotHistory(
        snapshots: <InstagramRelationshipSnapshot>[],
      );
    }

    return InstagramRelationshipSnapshotHistory(
      snapshots: rawSnapshots
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (snapshot) => InstagramRelationshipSnapshot.fromJson(
              Map<String, dynamic>.from(snapshot),
            ),
          )
          .toList(growable: false),
    );
  }

  static bool _looksLikeLegacySnapshot(Map<String, dynamic> json) {
    return json.containsKey('accountInstagramUserId') ||
        json.containsKey('followers') ||
        json.containsKey('following') ||
        json.containsKey('createdAt');
  }
}

class RelationshipReport {
  const RelationshipReport({
    required this.followers,
    required this.following,
    required this.mutual,
    required this.notFollowingBack,
    required this.fans,
  });

  final List<InstagramRelationshipUser> followers;
  final List<InstagramRelationshipUser> following;
  final List<InstagramRelationshipUser> mutual;
  final List<InstagramRelationshipUser> notFollowingBack;
  final List<InstagramRelationshipUser> fans;
}

class RelationshipHistoryReport {
  const RelationshipHistoryReport({
    required this.newFollowers,
    required this.lostFollowers,
    required this.newFollowing,
    required this.lostFollowing,
    required this.restrictedAccounts,
    required this.unrestrictedAccounts,
    required this.deletedAccounts,
    required this.reactivatedAccounts,
    required this.latestSnapshotCreatedAt,
    required this.previousSnapshotCreatedAt,
  });

  final List<InstagramRelationshipUser> newFollowers;
  final List<InstagramRelationshipUser> lostFollowers;
  final List<InstagramRelationshipUser> newFollowing;
  final List<InstagramRelationshipUser> lostFollowing;
  final List<InstagramRelationshipUser> restrictedAccounts;
  final List<InstagramRelationshipUser> unrestrictedAccounts;
  final List<InstagramRelationshipUser> deletedAccounts;
  final List<InstagramRelationshipUser> reactivatedAccounts;
  final String latestSnapshotCreatedAt;
  final String? previousSnapshotCreatedAt;

  bool get hasPreviousSnapshot => previousSnapshotCreatedAt != null;
}
