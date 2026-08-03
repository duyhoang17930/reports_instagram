import 'package:flutter/foundation.dart';

import '../core/errors/app_exception.dart';
import '../core/storage/instagram_session_storage.dart';
import '../core/storage/instagram_snapshot_storage.dart';
import '../core/utils/platform_support.dart';
import '../features/instagram/instagram_browser_transport.dart';
import '../features/instagram/instagram_client.dart';
import '../features/instagram/instagram_models.dart';
import '../features/instagram/instagram_sync_service.dart';
import '../features/relationships/relationship_models.dart';
import '../features/relationships/relationship_utils.dart';
import '../features/profile/profile_models.dart';
import '../features/stories/story_models.dart';
import '../features/stories/stories_service.dart';

class AppController extends ChangeNotifier {
  AppController({
    required InstagramSessionStore sessionStorage,
    required InstagramSnapshotStore snapshotStorage,
    required InstagramClient instagramClient,
    required InstagramBrowserTransport browserTransport,
    InstagramSyncService? syncService,
  }) : _sessionStorage = sessionStorage,
       _snapshotStorage = snapshotStorage,
       _browserTransport = browserTransport,
       _syncService =
           syncService ??
           InstagramSyncService(instagramClient: instagramClient),
       _storiesService = StoriesService();

  final InstagramSessionStore _sessionStorage;
  final InstagramSnapshotStore _snapshotStorage;
  final InstagramBrowserTransport _browserTransport;
  final InstagramSyncService _syncService;
  final StoriesService _storiesService;

  bool _isInitialized = false;
  bool _isAuthenticating = false;
  bool _isSyncing = false;
  String? _syncProgressMessage;
  InstagramSession? _session;
  InstagramRelationshipSnapshotHistory _snapshotHistory =
      const InstagramRelationshipSnapshotHistory(
        snapshots: <InstagramRelationshipSnapshot>[],
      );
  InstagramRelationshipSnapshot? _snapshot;
  InstagramSessionStatus _sessionStatus = InstagramSessionStatus.unknown;
  AppException? _authError;
  AppException? _syncError;
  InstagramUserProfile? _userProfile;

  bool get isInitialized => _isInitialized;
  bool get isSupportedPlatform => PlatformSupport.isMobile;
  bool get isAuthenticating => _isAuthenticating;
  bool get isSyncing => _isSyncing;
  String? get syncProgressMessage => _syncProgressMessage;
  InstagramSession? get session => _session;
  InstagramRelationshipSnapshot? get snapshot => _snapshot;
  InstagramRelationshipSnapshotHistory get snapshotHistory => _snapshotHistory;
  InstagramSessionStatus get sessionStatus => _sessionStatus;
  AppException? get authError => _authError;
  AppException? get syncError => _syncError;
  bool get isSignedIn => _session != null;
  bool get showSessionExpiredWarning =>
      _sessionStatus == InstagramSessionStatus.expired;
  String? get accountUsername => _session?.username ?? _snapshot?.username;
  String? get accountProfilePictureUrl => _userProfile?.profilePicUrl ?? _session?.profilePictureUrl;
  InstagramUserProfile? get userProfile => _userProfile;
  String? get accountFullName => _userProfile?.fullName;
  int? get accountFollowerCount => _userProfile?.followerCount;
  int? get accountFollowingCount => _userProfile?.followingCount;
  int? get accountMediaCount => _userProfile?.mediaCount;
  RelationshipReport? get relationshipReport =>
      _snapshot == null ? null : buildRelationshipReport(_snapshot!);
  RelationshipHistoryReport? get relationshipHistoryReport => _snapshot == null
      ? null
      : buildRelationshipHistoryReport(
          latestSnapshot: _snapshot!,
          previousSnapshot: _snapshotHistory.previous,
        );

  String get sessionStatusLabel {
    switch (_sessionStatus) {
      case InstagramSessionStatus.unknown:
        return _session == null ? 'Missing' : 'Stored locally';
      case InstagramSessionStatus.missing:
        return 'Missing';
      case InstagramSessionStatus.valid:
        return 'Valid';
      case InstagramSessionStatus.expired:
        return 'Expired';
    }
  }

  Future<void> initialize() async {
    if (!isSupportedPlatform) {
      _isInitialized = true;
      _sessionStatus = InstagramSessionStatus.missing;
      notifyListeners();
      return;
    }

    try {
      _session = await _sessionStorage.readSession();
      _snapshotHistory = await _snapshotStorage.readSnapshotHistory();
      _snapshot = _snapshotHistory.latest;
      _sessionStatus = _session == null
          ? InstagramSessionStatus.missing
          : InstagramSessionStatus.unknown;
    } catch (error) {
      _authError = _normalizeError(error);
      _sessionStatus = InstagramSessionStatus.missing;
    } finally {
      _isInitialized = true;
      notifyListeners();
    }
  }

  Future<void> reloadLocalState() async {
    if (!isSupportedPlatform) {
      return;
    }

    try {
      _session = await _sessionStorage.readSession();
      _snapshotHistory = await _snapshotStorage.readSnapshotHistory();
      _snapshot = _snapshotHistory.latest;
      if (_session == null) {
        _sessionStatus = InstagramSessionStatus.missing;
      } else if (_sessionStatus == InstagramSessionStatus.missing) {
        _sessionStatus = InstagramSessionStatus.unknown;
      }
    } catch (error) {
      _syncError = _normalizeError(error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> completeLogin(InstagramSession session) async {
    _isAuthenticating = true;
    _authError = null;
    notifyListeners();

    try {
      await _sessionStorage.saveSession(session);
      _session = session;
      _sessionStatus = InstagramSessionStatus.unknown;
      _syncError = null;
    } catch (error) {
      _session = null;
      final appError = _normalizeError(error);
      _authError = appError;
      _sessionStatus = InstagramSessionStatus.missing;
      throw appError;
    } finally {
      _isAuthenticating = false;
      notifyListeners();
    }
  }

  void registerLoginIssue(AppException error) {
    _authError = error;
    notifyListeners();
  }

  void clearAuthError() {
    if (_authError == null) {
      return;
    }

    _authError = null;
    notifyListeners();
  }

  Future<void> syncNow() async {
    if (_isSyncing) {
      return;
    }

    _isSyncing = true;
    _syncError = null;
    _syncProgressMessage = 'Preparing sync';
    notifyListeners();

    try {
      final storedSession = await _sessionStorage.readSession();
      if (storedSession == null) {
        throw const AppException(
          AppExceptionType.missingSession,
          'The stored Instagram session is missing. Please sign in again.',
        );
      }

      await _browserTransport.ensureReadyForSession(storedSession);
      final snapshot = await _syncService.sync(
        session: storedSession,
        executeGet: _browserTransport.executeGet,
        onProgress: (message) {
          _syncProgressMessage = message;
          notifyListeners();
        },
      );
      await _snapshotStorage.saveSnapshot(snapshot);
      _snapshotHistory = await _snapshotStorage.readSnapshotHistory();
      _snapshot = _snapshotHistory.latest;
      _session = await _sessionStorage.readSession();
      _sessionStatus = InstagramSessionStatus.valid;
    } catch (error) {
      final appError = _normalizeError(error);
      _syncError = appError;
      if (appError.type == AppExceptionType.sessionExpired ||
          appError.type == AppExceptionType.unauthorized ||
          appError.type == AppExceptionType.forbidden) {
        _sessionStatus = InstagramSessionStatus.expired;
      }
    } finally {
      _isSyncing = false;
      _syncProgressMessage = null;
      notifyListeners();
    }
  }

  Future<InstagramStoriesResult> fetchStories() async {
    try {
      final storedSession = await _sessionStorage.readSession();
      if (storedSession == null) {
        throw const AppException(
          AppExceptionType.missingSession,
          'The stored Instagram session is missing. Please sign in again.',
        );
      }

      await _browserTransport.ensureReadyForSession(storedSession);

      // Get user IDs from following list
      if (_snapshot == null) {
        return const InstagramStoriesResult(stories: [], totalCount: 0);
      }

      final followingUserIds = _snapshot!.following
          .map((user) => user.instagramUserId)
          .take(50)
          .toList();

      if (followingUserIds.isEmpty) {
        return const InstagramStoriesResult(stories: [], totalCount: 0);
      }

      final result = await _storiesService.fetchStoriesForUsers(
        session: storedSession,
        executePost: (uri, formData) => _browserTransport.executePost(
          uri: uri,
          formData: formData,
        ),
        userIds: followingUserIds,
      );

      return result;
    } catch (error) {
      final appError = _normalizeError(error);
      throw appError;
    }
  }

  Future<InstagramUserProfile?> fetchUserProfile() async {
    try {
      final storedSession = await _sessionStorage.readSession();
      if (storedSession == null) {
        throw const AppException(
          AppExceptionType.missingSession,
          'The stored Instagram session is missing. Please sign in again.',
        );
      }

      await _browserTransport.ensureReadyForSession(storedSession);

      final profile = await _storiesService.fetchUserProfile(
        session: storedSession,
        executePost: (uri, formData) => _browserTransport.executePost(uri: uri, formData: formData),
      );

      _userProfile = profile;
      notifyListeners();
      return profile;
    } catch (error) {
      final appError = _normalizeError(error);
      throw appError;
    }
  }

  Future<InstagramStoriesResult> fetchUserStory() async {
    try {
      final storedSession = await _sessionStorage.readSession();
      if (storedSession == null) {
        throw const AppException(
          AppExceptionType.missingSession,
          'The stored Instagram session is missing. Please sign in again.',
        );
      }

      await _browserTransport.ensureReadyForSession(storedSession);

      // Get the user's own Instagram user ID
      final userId = storedSession.instagramUserId;
      if (userId.isEmpty) {
        return const InstagramStoriesResult(stories: [], totalCount: 0);
      }

      final result = await _storiesService.fetchUserStory(
        session: storedSession,
        executePost: (uri, formData) => _browserTransport.executePost(uri: uri, formData: formData),
        userId: userId,
      );

      return result;
    } catch (error) {
      final appError = _normalizeError(error);
      throw appError;
    }
  }

  Future<void> clearCachedFollowerData() async {
    try {
      await _snapshotStorage.clearSnapshot();
      _snapshot = null;
      _snapshotHistory = const InstagramRelationshipSnapshotHistory(
        snapshots: <InstagramRelationshipSnapshot>[],
      );
      _syncError = null;
    } catch (error) {
      _syncError = _normalizeError(error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> deleteLocalSession() async {
    try {
      await _sessionStorage.clearSession();
      await _browserTransport.clear();
      _session = null;
      _sessionStatus = InstagramSessionStatus.missing;
      _authError = null;
    } catch (error) {
      _authError = _normalizeError(error);
    } finally {
      notifyListeners();
    }
  }

  Future<void> disconnectInstagram() async {
    try {
      await _sessionStorage.clearSession();
      await _snapshotStorage.clearSnapshot();
      await _browserTransport.clear();
      _session = null;
      _snapshot = null;
      _snapshotHistory = const InstagramRelationshipSnapshotHistory(
        snapshots: <InstagramRelationshipSnapshot>[],
      );
      _sessionStatus = InstagramSessionStatus.missing;
      _authError = null;
      _syncError = null;
    } catch (error) {
      final appError = _normalizeError(error);
      _authError = appError;
      _syncError = appError;
    } finally {
      notifyListeners();
    }
  }

  Future<void> deleteAllLocalData() async {
    await disconnectInstagram();
  }

  AppException _normalizeError(Object error) {
    if (error is AppException) {
      return error;
    }

    return AppException(AppExceptionType.unknown, error.toString());
  }
}
