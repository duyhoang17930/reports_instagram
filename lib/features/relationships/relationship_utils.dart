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

List<InstagramRelationshipUser> calculateNewFollowers({
  required List<InstagramRelationshipUser> latestFollowers,
  required List<InstagramRelationshipUser> previousFollowers,
}) {
  return _calculateAddedUsers(
    latestUsers: latestFollowers,
    previousUsers: previousFollowers,
  );
}

List<InstagramRelationshipUser> calculateLostFollowers({
  required List<InstagramRelationshipUser> latestFollowers,
  required List<InstagramRelationshipUser> previousFollowers,
}) {
  return _calculateRemovedUsers(
    latestUsers: latestFollowers,
    previousUsers: previousFollowers,
  );
}

List<InstagramRelationshipUser> calculateNewFollowing({
  required List<InstagramRelationshipUser> latestFollowing,
  required List<InstagramRelationshipUser> previousFollowing,
}) {
  return _calculateAddedUsers(
    latestUsers: latestFollowing,
    previousUsers: previousFollowing,
  );
}

List<InstagramRelationshipUser> calculateLostFollowing({
  required List<InstagramRelationshipUser> latestFollowing,
  required List<InstagramRelationshipUser> previousFollowing,
}) {
  return _calculateRemovedUsers(
    latestUsers: latestFollowing,
    previousUsers: previousFollowing,
  );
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

RelationshipHistoryReport buildRelationshipHistoryReport({
  required InstagramRelationshipSnapshot latestSnapshot,
  InstagramRelationshipSnapshot? previousSnapshot,
}) {
  if (previousSnapshot == null) {
    return RelationshipHistoryReport(
      newFollowers: const <InstagramRelationshipUser>[],
      lostFollowers: const <InstagramRelationshipUser>[],
      newFollowing: const <InstagramRelationshipUser>[],
      lostFollowing: const <InstagramRelationshipUser>[],
      restrictedAccounts: const <InstagramRelationshipUser>[],
      unrestrictedAccounts: const <InstagramRelationshipUser>[],
      deletedAccounts: const <InstagramRelationshipUser>[],
      reactivatedAccounts: const <InstagramRelationshipUser>[],
      latestSnapshotCreatedAt: latestSnapshot.createdAt,
      previousSnapshotCreatedAt: null,
    );
  }

  final latestFollowers = deduplicateUsers(latestSnapshot.followers);
  final previousFollowers = deduplicateUsers(previousSnapshot.followers);
  final latestFollowing = deduplicateUsers(latestSnapshot.following);
  final previousFollowing = deduplicateUsers(previousSnapshot.following);

  return RelationshipHistoryReport(
    newFollowers: calculateNewFollowers(
      latestFollowers: latestFollowers,
      previousFollowers: previousFollowers,
    ),
    lostFollowers: calculateLostFollowers(
      latestFollowers: latestFollowers,
      previousFollowers: previousFollowers,
    ),
    newFollowing: calculateNewFollowing(
      latestFollowing: latestFollowing,
      previousFollowing: previousFollowing,
    ),
    lostFollowing: calculateLostFollowing(
      latestFollowing: latestFollowing,
      previousFollowing: previousFollowing,
    ),
    // Restricted/unrestricted accounts - from snapshot history
    restrictedAccounts: latestSnapshot.restrictedAccounts,
    unrestrictedAccounts: latestSnapshot.unRestrictedAccounts,
    // Deleted/reactived accounts - from snapshot history
    deletedAccounts: latestSnapshot.deletedAccounts,
    reactivatedAccounts: latestSnapshot.reactivatedAccounts,
    latestSnapshotCreatedAt: latestSnapshot.createdAt,
    previousSnapshotCreatedAt: previousSnapshot.createdAt,
  );
}

List<InstagramRelationshipUser> _calculateAddedUsers({
  required List<InstagramRelationshipUser> latestUsers,
  required List<InstagramRelationshipUser> previousUsers,
}) {
  final previousIds = previousUsers.map((user) => user.instagramUserId).toSet();

  return latestUsers
      .where((user) => !previousIds.contains(user.instagramUserId))
      .toList(growable: false);
}

List<InstagramRelationshipUser> _calculateRemovedUsers({
  required List<InstagramRelationshipUser> latestUsers,
  required List<InstagramRelationshipUser> previousUsers,
}) {
  final latestIds = latestUsers.map((user) => user.instagramUserId).toSet();

  return previousUsers
      .where((user) => !latestIds.contains(user.instagramUserId))
      .toList(growable: false);
}
