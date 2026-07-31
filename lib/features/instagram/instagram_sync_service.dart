import '../../core/errors/app_exception.dart';
import '../relationships/relationship_models.dart';
import '../relationships/relationship_utils.dart';
import 'instagram_client.dart';
import 'instagram_config.dart';
import 'instagram_models.dart';

class InstagramSyncService {
  InstagramSyncService({
    required InstagramClient instagramClient,
    InstagramClientConfig config = const InstagramClientConfig(),
  })  : _instagramClient = instagramClient,
        _config = config;

  final InstagramClient _instagramClient;
  final InstagramClientConfig _config;

  bool _syncInProgress = false;

  Future<InstagramRelationshipSnapshot> sync({
    required void Function(String message) onProgress,
  }) async {
    if (_syncInProgress) {
      throw const AppException(
        AppExceptionType.partialPaginationFailure,
        'A sync is already running.',
      );
    }

    _syncInProgress = true;

    try {
      onProgress('Validating Instagram session');
      final validation = await _instagramClient.validateSession();
      if (!validation.isValid || validation.session == null) {
        throw const AppException(
          AppExceptionType.sessionExpired,
          'The Instagram session could not be validated.',
        );
      }

      final session = validation.session!;
      final followers = await _fetchAllPages(
        label: 'followers',
        fetchPage: (cursor) => _instagramClient.fetchFollowers(maxId: cursor),
        onProgress: onProgress,
      );
      final following = await _fetchAllPages(
        label: 'following',
        fetchPage: (cursor) => _instagramClient.fetchFollowing(maxId: cursor),
        onProgress: onProgress,
      );

      onProgress('Saving local snapshot');

      return InstagramRelationshipSnapshot(
        accountInstagramUserId: session.instagramUserId,
        username: session.username,
        followers: deduplicateUsers(followers),
        following: deduplicateUsers(following),
        createdAt: DateTime.now().toUtc().toIso8601String(),
      );
    } finally {
      _syncInProgress = false;
    }
  }

  Future<List<InstagramRelationshipUser>> _fetchAllPages({
    required String label,
    required Future<InstagramRelationshipPage> Function(String? cursor) fetchPage,
    required void Function(String message) onProgress,
  }) async {
    final users = <InstagramRelationshipUser>[];
    String? nextMaxId;

    for (var page = 1; page <= _config.maxPagesPerSync; page++) {
      onProgress('Fetching $label: page $page');
      final response = await fetchPage(nextMaxId);
      users.addAll(response.users);

      if (!response.hasMore || response.nextMaxId == null) {
        return users;
      }

      if (response.nextMaxId == nextMaxId) {
        throw const AppException(
          AppExceptionType.schemaChanged,
          'Instagram returned the same pagination cursor twice.',
        );
      }

      nextMaxId = response.nextMaxId;
    }

    throw AppException(
      AppExceptionType.partialPaginationFailure,
      'Sync hit MAX_PAGES_PER_SYNC (${_config.maxPagesPerSync}) before pagination completed.',
    );
  }
}
