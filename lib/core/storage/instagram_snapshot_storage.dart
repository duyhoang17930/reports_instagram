import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../features/relationships/relationship_models.dart';
import '../errors/app_exception.dart';

abstract class InstagramSnapshotStore {
  Future<InstagramRelationshipSnapshotHistory> readSnapshotHistory();

  Future<InstagramRelationshipSnapshot?> readSnapshot();

  Future<void> saveSnapshot(InstagramRelationshipSnapshot snapshot);

  Future<void> clearSnapshot();
}

class InstagramSnapshotStorage implements InstagramSnapshotStore {
  InstagramSnapshotStorage({Future<Directory> Function()? directoryProvider})
    : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  static const String _snapshotFileName =
      'instagram_relationship_snapshot_v1.json';

  final Future<Directory> Function() _directoryProvider;

  @override
  Future<InstagramRelationshipSnapshotHistory> readSnapshotHistory() async {
    try {
      final file = await _snapshotFile();
      if (!await file.exists()) {
        return const InstagramRelationshipSnapshotHistory(
          snapshots: <InstagramRelationshipSnapshot>[],
        );
      }

      final rawJson = await file.readAsString();
      if (rawJson.trim().isEmpty) {
        return const InstagramRelationshipSnapshotHistory(
          snapshots: <InstagramRelationshipSnapshot>[],
        );
      }

      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        throw const AppException(
          AppExceptionType.storageFailure,
          'Stored relationship snapshot payload was not a JSON object.',
        );
      }

      return InstagramRelationshipSnapshotHistory.fromJson(decoded);
    } on AppException {
      rethrow;
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.storageFailure,
        'Failed to read the saved Instagram snapshot history.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Future<InstagramRelationshipSnapshot?> readSnapshot() async {
    final history = await readSnapshotHistory();
    return history.latest;
  }

  @override
  Future<void> saveSnapshot(InstagramRelationshipSnapshot snapshot) async {
    try {
      final file = await _snapshotFile();
      final existingHistory = await readSnapshotHistory();
      final nextHistory = existingHistory.push(snapshot);
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(nextHistory.toJson()));
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.storageFailure,
        'Failed to save the Instagram snapshot locally.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Future<void> clearSnapshot() async {
    try {
      final file = await _snapshotFile();
      if (await file.exists()) {
        await file.delete();
      }
    } catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.storageFailure,
        'Failed to delete the local Instagram snapshot.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  Future<File> _snapshotFile() async {
    final directory = await _directoryProvider();
    return File(p.join(directory.path, _snapshotFileName));
  }
}
