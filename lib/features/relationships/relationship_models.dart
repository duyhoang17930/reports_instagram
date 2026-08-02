import '../instagram/instagram_models.dart';

class InstagramRelationshipSnapshot {
  const InstagramRelationshipSnapshot({
    required this.accountInstagramUserId,
    required this.username,
    required this.followers,
    required this.following,
    required this.createdAt,
  });

  final String accountInstagramUserId;
  final String? username;
  final List<InstagramRelationshipUser> followers;
  final List<InstagramRelationshipUser> following;
  final String createdAt;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'accountInstagramUserId': accountInstagramUserId,
      'username': username,
      'followers': followers.map((user) => user.toJson()).toList(),
      'following': following.map((user) => user.toJson()).toList(),
      'createdAt': createdAt,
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
    required this.latestSnapshotCreatedAt,
    required this.previousSnapshotCreatedAt,
  });

  final List<InstagramRelationshipUser> newFollowers;
  final List<InstagramRelationshipUser> lostFollowers;
  final List<InstagramRelationshipUser> newFollowing;
  final List<InstagramRelationshipUser> lostFollowing;
  final String latestSnapshotCreatedAt;
  final String? previousSnapshotCreatedAt;

  bool get hasPreviousSnapshot => previousSnapshotCreatedAt != null;
}
