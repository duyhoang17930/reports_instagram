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
      createdAt: json['createdAt']?.toString() ?? DateTime.now().toIso8601String(),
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
