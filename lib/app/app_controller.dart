import 'package:flutter/foundation.dart';

import '../core/errors/app_exception.dart';
import '../core/storage/instagram_session_storage.dart';
import '../core/storage/instagram_profile_storage.dart';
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
    required InstagramProfileStore profileStorage,
    required InstagramClient instagramClient,
    required InstagramBrowserTransport browserTransport,
    InstagramSyncService? syncService,
  }) : _sessionStorage = sessionStorage,
       _snapshotStorage = snapshotStorage,
       _profileStorage = profileStorage,
       _browserTransport = browserTransport,
       _syncService =
           syncService ??
           InstagramSyncService(instagramClient: instagramClient),
       _storiesService = StoriesService();

  final InstagramSessionStore _sessionStorage;
  final InstagramSnapshotStore _snapshotStorage;
  final InstagramProfileStore _profileStorage;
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
  AboutThisAccountResult? _aboutThisAccountResult;
  AccountEditDataResult? _accountEditDataResult;
  String? _pageProfilePictureUrl;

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
  String? get accountUsername {
    // Try userProfile first (from story or GraphQL)
    if (_userProfile?.username != null && _userProfile!.username.isNotEmpty) {
      return _userProfile!.username;
    }
    // Try session first
    if (_session?.username != null && _session!.username!.isNotEmpty) {
      return _session!.username;
    }
    // Try account edit data
    if (_accountEditDataResult?.username != null && _accountEditDataResult!.username!.isNotEmpty) {
      return _accountEditDataResult!.username;
    }
    // Try about this account result
    if (_aboutThisAccountResult?.username != null && _aboutThisAccountResult!.username!.isNotEmpty) {
      return _aboutThisAccountResult!.username;
    }
    // Try snapshot
    if (_snapshot?.username != null && _snapshot!.username!.isNotEmpty) {
      return _snapshot!.username;
    }
    // Try to find user's own profile in followers/following list
    if (_snapshot != null) {
      final userId = _session?.instagramUserId ?? _snapshot!.accountInstagramUserId;
      for (final follower in _snapshot!.followers) {
        if (follower.instagramUserId == userId) {
          return follower.username;
        }
      }
      for (final following in _snapshot!.following) {
        if (following.instagramUserId == userId) {
          return following.username;
        }
      }
    }
    return null;
  }
  AboutThisAccountResult? get aboutThisAccountResult => _aboutThisAccountResult;
  AccountEditDataResult? get accountEditDataResult => _accountEditDataResult;
  String? get accountProfilePictureUrl {
    // Try userProfile first (from GraphQL)
    if (_userProfile?.profilePicUrl != null && _userProfile!.profilePicUrl.isNotEmpty) {
      return _userProfile!.profilePicUrl;
    }
    // Try session's profile picture
    if (_session?.profilePictureUrl != null && _session!.profilePictureUrl!.isNotEmpty) {
      return _session!.profilePictureUrl;
    }
    // Try to find user's own profile in followers/following list
    if (_snapshot != null) {
      final userId = _session?.instagramUserId ?? _snapshot!.accountInstagramUserId;
      for (final follower in _snapshot!.followers) {
        if (follower.instagramUserId == userId) {
          return follower.profilePictureUrl;
        }
      }
      for (final following in _snapshot!.following) {
        if (following.instagramUserId == userId) {
          return following.profilePictureUrl;
        }
      }
    }
    // Try page-extracted profile picture (from DOM)
    if (_pageProfilePictureUrl != null && _pageProfilePictureUrl!.isNotEmpty) {
      return _pageProfilePictureUrl;
    }
    // Note: Instagram CDN URLs without proper auth tokens will return 403
    // We don't use a fallback URL here to avoid 403 errors
    return null;
  }
  InstagramUserProfile? get userProfile => _userProfile;
  String? get accountFullName {
    // Try userProfile first
    if (_userProfile?.fullName != null && _userProfile!.fullName!.isNotEmpty) {
      return _userProfile!.fullName;
    }
    // Try to find user's own profile in followers/following list
    if (_snapshot != null) {
      final userId = _session?.instagramUserId ?? _snapshot!.accountInstagramUserId;
      for (final follower in _snapshot!.followers) {
        if (follower.instagramUserId == userId) {
          return follower.fullName;
        }
      }
      for (final following in _snapshot!.following) {
        if (following.instagramUserId == userId) {
          return following.fullName;
        }
      }
    }
    return null;
  }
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
      // Load user profile from storage
      _userProfile = await _profileStorage.readProfile();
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
        executeJavascript: (source) => _browserTransport.evaluateJavascript(source),
      );

      _userProfile = profile;
      notifyListeners();
      return profile;
    } catch (error) {
      final appError = _normalizeError(error);
      throw appError;
    }
  }

  /// Fetches user avatar and username using the wbloks "about this account" endpoint
  Future<AboutThisAccountResult> fetchUserAboutThisAccount() async {
    try {
      final storedSession = await _sessionStorage.readSession();
      if (storedSession == null) {
        throw const AppException(
          AppExceptionType.missingSession,
          'The stored Instagram session is missing. Please sign in again.',
        );
      }

      await _browserTransport.ensureReadyForSession(storedSession);

      // Use the logged-in user's own ID as target
      final targetUserId = storedSession.instagramUserId;

      // Get form tokens (fb_dtsg, jazoest, lsd) from the transport
      final formTokens = _browserTransport.formTokens;

      final result = await _storiesService.fetchAboutThisAccount(
        session: storedSession,
        targetUserId: targetUserId,
        formTokens: formTokens,
        executePost: (uri, formData) => _browserTransport.executePost(uri: uri, formData: formData),
        executeJavascript: (source) => _browserTransport.evaluateJavascript(source),
      );

      _aboutThisAccountResult = result;
      notifyListeners();
      return result;
    } catch (error) {
      final appError = _normalizeError(error);
      throw appError;
    }
  }

  /// Fetches user account edit data from Instagram's web_form_data endpoint
  /// This provides username, email, birthday, and other account information
  Future<AccountEditDataResult> fetchAccountEditData() async {
    try {
      final storedSession = await _sessionStorage.readSession();
      if (storedSession == null) {
        throw const AppException(
          AppExceptionType.missingSession,
          'The stored Instagram session is missing. Please sign in again.',
        );
      }

      await _browserTransport.ensureReadyForSession(storedSession);

      final result = await _storiesService.fetchAccountEditData(
        session: storedSession,
        executeGet: (uri) => _browserTransport.executeGet(uri),
      );

      _accountEditDataResult = result;
      notifyListeners();
      return result;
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

      // Extract user profile info from the story and save it
      if (result.stories.isNotEmpty) {
        final story = result.stories.first;
        if (story.username.isNotEmpty || story.profilePictureUrl != null) {
          _userProfile = InstagramUserProfile(
            pk: story.userId,
            username: story.username,
            fullName: story.username, // Use username as display name fallback
            profilePicUrl: story.profilePictureUrl ?? '',
            hdProfilePicUrl: null,
            followerCount: 0,
            followingCount: 0,
            mediaCount: 0,
            isPrivate: false,
            isVerified: false,
            bio: null,
            hasStory: story.hasStory,
          );
          // Save to local storage
          await _profileStorage.saveProfile(_userProfile!);
          notifyListeners();
          debugPrint('Saved user profile from story: username=${story.username}, avatar=${story.profilePictureUrl}');
        }
      }

      return result;
    } catch (error) {
      final appError = _normalizeError(error);
      throw appError;
    }
  }

  /// Executes JavaScript code in the Instagram WebView context.
  /// This allows making requests with Instagram's own cookies and tokens automatically included.
  Future<String?> executeJavascriptInWebView(String source) async {
    try {
      final storedSession = await _sessionStorage.readSession();
      if (storedSession == null) {
        throw const AppException(
          AppExceptionType.missingSession,
          'The stored Instagram session is missing. Please sign in again.',
        );
      }

      await _browserTransport.ensureReadyForSession(storedSession);
      return await _browserTransport.evaluateJavascript(source);
    } catch (error) {
      final appError = _normalizeError(error);
      throw appError;
    }
  }

  /// Extracts profile picture directly from the Instagram page DOM.
  /// This queries the page elements after the WebView is logged in.
  Future<String?> extractProfilePictureFromPage() async {
    try {
      final storedSession = await _sessionStorage.readSession();
      if (storedSession == null) {
        throw const AppException(
          AppExceptionType.missingSession,
          'The stored Instagram session is missing. Please sign in again.',
        );
      }

      await _browserTransport.ensureReadyForSession(storedSession);
      final profilePicUrl = await _browserTransport.extractProfilePictureFromPage();
      if (profilePicUrl != null && profilePicUrl.isNotEmpty) {
        _pageProfilePictureUrl = profilePicUrl;
        notifyListeners();
      }
      return profilePicUrl;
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
      await _profileStorage.clearProfile();
      await _browserTransport.clear();
      _session = null;
      _snapshot = null;
      _userProfile = null;
      _aboutThisAccountResult = null;
      _accountEditDataResult = null;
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
