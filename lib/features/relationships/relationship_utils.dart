import '../instagram/instagram_models.dart';
import 'relationship_models.dart';

List<InstagramRelationshipUser> deduplicateUsers(
  Iterable<InstagramRelationshipUser> users,
) {
  final seen = <String>{};
  final result = <InstagramRelationshipUser>[];

  for (final user in users) {
    if (user.instagramUserId.isEmpty || seen.contains(user.instagramUserId)) {
      continue;
    }

    seen.add(user.instagramUserId);
    result.add(user);
  }

  return result;
}

List<InstagramRelationshipUser> calculateMutual({
  required List<InstagramRelationshipUser> followers,
  required List<InstagramRelationshipUser> following,
}) {
  final followingIds = following.map((user) => user.instagramUserId).toSet();

  return followers
      .where((user) => followingIds.contains(user.instagramUserId))
      .toList(growable: false);
}

List<InstagramRelationshipUser> calculateNotFollowingBack({
  required List<InstagramRelationshipUser> followers,
  required List<InstagramRelationshipUser> following,
}) {
  final followerIds = followers.map((user) => user.instagramUserId).toSet();

  return following
      .where((user) => !followerIds.contains(user.instagramUserId))
      .toList(growable: false);
}

List<InstagramRelationshipUser> calculateFans({
  required List<InstagramRelationshipUser> followers,
  required List<InstagramRelationshipUser> following,
}) {
  final followingIds = following.map((user) => user.instagramUserId).toSet();

  return followers
      .where((user) => !followingIds.contains(user.instagramUserId))
      .toList(growable: false);
}

RelationshipReport buildRelationshipReport(
  InstagramRelationshipSnapshot snapshot,
) {
  final deduplicatedFollowers = deduplicateUsers(snapshot.followers);
  final deduplicatedFollowing = deduplicateUsers(snapshot.following);

  return RelationshipReport(
    followers: deduplicatedFollowers,
    following: deduplicatedFollowing,
    mutual: calculateMutual(
      followers: deduplicatedFollowers,
      following: deduplicatedFollowing,
    ),
    notFollowingBack: calculateNotFollowingBack(
      followers: deduplicatedFollowers,
      following: deduplicatedFollowing,
    ),
    fans: calculateFans(
      followers: deduplicatedFollowers,
      following: deduplicatedFollowing,
    ),
  );
}
