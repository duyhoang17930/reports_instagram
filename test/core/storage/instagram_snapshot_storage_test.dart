import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reports_instagram/core/storage/instagram_snapshot_storage.dart';
import 'package:reports_instagram/features/instagram/instagram_models.dart';
import 'package:reports_instagram/features/relationships/relationship_models.dart';

void main() {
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

  test('saves latest snapshot history and clears it', () async {
    final tempDirectory = await Directory.systemTemp.createTemp(
      'instagram_snapshot_storage_test_',
    );
    addTearDown(() => tempDirectory.delete(recursive: true));

    final storage = InstagramSnapshotStorage(
      directoryProvider: () async => tempDirectory,
    );
    final firstSnapshot = snapshot(
      createdAt: DateTime.utc(2026, 1, 1).toIso8601String(),
      followers: <InstagramRelationshipUser>[user('1', 'alice')],
      following: <InstagramRelationshipUser>[user('2', 'bob')],
    );
    final secondSnapshot = snapshot(
      createdAt: DateTime.utc(2026, 1, 2).toIso8601String(),
      followers: <InstagramRelationshipUser>[
        user('1', 'alice'),
        user('3', 'charlie'),
      ],
      following: <InstagramRelationshipUser>[
        user('2', 'bob'),
        user('4', 'dana'),
      ],
    );

    await storage.saveSnapshot(firstSnapshot);
    await storage.saveSnapshot(secondSnapshot);

    final restoredLatest = await storage.readSnapshot();
    final restoredHistory = await storage.readSnapshotHistory();

    expect(restoredLatest, isNotNull);
    expect(restoredLatest?.createdAt, secondSnapshot.createdAt);
    expect(restoredHistory.snapshots.length, 2);
    expect(restoredHistory.latest?.createdAt, secondSnapshot.createdAt);
    expect(restoredHistory.previous?.createdAt, firstSnapshot.createdAt);
    expect(restoredHistory.latest?.followers.last.username, 'charlie');
    expect(restoredHistory.previous?.following.single.username, 'bob');

    await storage.clearSnapshot();

    final clearedHistory = await storage.readSnapshotHistory();

    expect(await storage.readSnapshot(), isNull);
    expect(clearedHistory.snapshots, isEmpty);
    expect(clearedHistory.latest, isNull);
  });

  test('migrates a legacy single-snapshot payload into history reads', () async {
    final tempDirectory = await Directory.systemTemp.createTemp(
      'instagram_snapshot_storage_legacy_test_',
    );
    addTearDown(() => tempDirectory.delete(recursive: true));

    final storage = InstagramSnapshotStorage(
      directoryProvider: () async => tempDirectory,
    );
    final legacySnapshot = snapshot(
      createdAt: DateTime.utc(2026, 1, 3).toIso8601String(),
      followers: <InstagramRelationshipUser>[user('10', 'legacy_follower')],
      following: <InstagramRelationshipUser>[user('20', 'legacy_following')],
    );
    final legacyFile = File(
      '${tempDirectory.path}${Platform.pathSeparator}instagram_relationship_snapshot_v1.json',
    );

    await legacyFile.writeAsString(jsonEncode(legacySnapshot.toJson()));

    final restoredHistory = await storage.readSnapshotHistory();

    expect(restoredHistory.snapshots.length, 1);
    expect(restoredHistory.latest?.createdAt, legacySnapshot.createdAt);
    expect(restoredHistory.previous, isNull);
    expect(
      restoredHistory.latest?.followers.single.username,
      'legacy_follower',
    );
  });
}
