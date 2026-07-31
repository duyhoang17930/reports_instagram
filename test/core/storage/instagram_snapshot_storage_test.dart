import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reports_instagram/core/storage/instagram_snapshot_storage.dart';
import 'package:reports_instagram/features/instagram/instagram_models.dart';
import 'package:reports_instagram/features/relationships/relationship_models.dart';

void main() {
  test('saves, reads, and clears a local relationship snapshot', () async {
    final tempDirectory = await Directory.systemTemp.createTemp(
      'instagram_snapshot_storage_test_',
    );
    addTearDown(() => tempDirectory.delete(recursive: true));

    final storage = InstagramSnapshotStorage(
      directoryProvider: () async => tempDirectory,
    );
    final snapshot = InstagramRelationshipSnapshot(
      accountInstagramUserId: '42',
      username: 'demo_account',
      followers: const <InstagramRelationshipUser>[
        InstagramRelationshipUser(
          instagramUserId: '1',
          username: 'alice',
          fullName: 'Alice Doe',
          profilePictureUrl: null,
          isPrivate: false,
          isVerified: false,
        ),
      ],
      following: const <InstagramRelationshipUser>[
        InstagramRelationshipUser(
          instagramUserId: '2',
          username: 'bob',
          fullName: 'Bob Smith',
          profilePictureUrl: null,
          isPrivate: true,
          isVerified: false,
        ),
      ],
      createdAt: DateTime.utc(2026, 1, 1).toIso8601String(),
    );

    await storage.saveSnapshot(snapshot);
    final restored = await storage.readSnapshot();

    expect(restored, isNotNull);
    expect(restored?.accountInstagramUserId, '42');
    expect(restored?.followers.single.username, 'alice');
    expect(restored?.following.single.username, 'bob');

    await storage.clearSnapshot();

    expect(await storage.readSnapshot(), isNull);
  });
}
