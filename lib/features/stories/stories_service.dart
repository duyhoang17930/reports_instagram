import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../instagram/instagram_client.dart';
import '../instagram/instagram_models.dart';
import '../profile/profile_models.dart';
import 'story_models.dart';

class StoriesService {
  /// Fetches user profile data using GraphQL query
  Future<InstagramUserProfile> fetchUserProfile({
    required InstagramSession session,
    required Future<InstagramTransportResponse> Function(Uri, Map<String, String>) executePost,
  }) async {
    try {
      final uri = Uri.parse('https://www.instagram.com/api/graphql/');

      final variables = {
        'enable_integrity_filters': true,
        'id': session.instagramUserId,
        '__relay_internal__pv__PolarisCannesGuardianExperienceEnabledrelayprovider': true,
        '__relay_internal__pv__PolarisCASB976ProfileEnabledrelayprovider': false,
        '__relay_internal__pv__PolarisWebSchoolsEnabledrelayprovider': false,
        '__relay_internal__pv__PolarisRepostsConsumptionEnabledrelayprovider': true,
        '__relay_internal__pv__PolarisShortDramaEnabledrelayprovider': false,
        '__relay_internal__pv__PolarisLongformEnabledrelayprovider': false,
      };

      final docId = '37354402187538639';

      final formData = <String, String>{
        'av': session.instagramUserId,
        '__d': 'www',
        '__user': '0',
        '__a': '1',
        '__req': 'x',
        '__hs': '20668.HYP:instagram_web_pkg.2.1...0',
        'dpr': '1',
        '__ccg': 'EXCELLENT',
        '__rev': '1044339756',
        '__s': 'd8h1jt:qxmbn6:nd5d81',
        '__hsi': '7669830547535891057',
        'variables': jsonEncode(variables),
        'doc_id': docId,
      };

      final response = await executePost(uri, formData);
      return _parseProfileResponse(response.body);
    } catch (error) {
      debugPrint('Error fetching user profile: $error');
      rethrow;
    }
  }

  InstagramUserProfile _parseProfileResponse(String body) {
    try {
      dynamic jsonData;

      if (body.startsWith('for (;;);')) {
        jsonData = jsonDecode(body.substring(9));
      } else if (body.startsWith('{')) {
        jsonData = jsonDecode(body);
      } else {
        throw const FormatException('Invalid response format');
      }

      if (jsonData == null) {
        throw const FormatException('Empty response');
      }

      // GraphQL responses wrap data in a "data" object
      if (jsonData is Map<String, dynamic> && jsonData.containsKey('data')) {
        final data = jsonData['data'] as Map<String, dynamic>?;
        if (data != null) {
          jsonData = data;
        }
      }

      return InstagramUserProfile.fromJson(jsonData);
    } catch (e) {
      debugPrint('Error parsing profile response: $e');
      rethrow;
    }
  }

  /// Fetches stories using the browser-based approach
  Future<InstagramStoriesResult> fetchStoriesForUsers({
    required InstagramSession session,
    required InstagramBrowserRequestExecutor executeGet,
    required List<String> userIds,
  }) async {
    if (userIds.isEmpty) {
      return const InstagramStoriesResult(stories: [], totalCount: 0);
    }

    try {
      // Use a simple GET request to the stories endpoint instead
      final storiesUri = Uri.parse(
        'https://www.instagram.com/api/v1/feed/reels_tray/',
      );

      final response = await executeGet(storiesUri);
      return _parseReelsTrayResponse(response.body);
    } catch (error) {
      debugPrint('Error fetching stories for users: $error');
      rethrow;
    }
  }

  /// Fetches the user's own story using GraphQL query
  Future<InstagramStoriesResult> fetchUserStory({
    required InstagramSession session,
    required Future<InstagramTransportResponse> Function(Uri, Map<String, String>) executePost,
    required String userId,
  }) async {
    try {
      final uri = Uri.parse('https://www.instagram.com/graphql/query/');

      final variables = {
        'reel_ids_arr': [userId],
        '__relay_internal__pv__PolarisCommunityNoteStoriesLabelEnabledrelayprovider': true,
      };

      final docId = '27620632657555742';

      final formData = <String, String>{
        'av': session.instagramUserId,
        '__d': 'www',
        '__user': '0',
        '__a': '1',
        '__req': 'p',
        '__hs': '20668.HYP:instagram_web_pkg.2.1...0',
        'dpr': '1',
        '__ccg': 'EXCELLENT',
        '__rev': '1044339756',
        '__s': 'lhjizr:qxmbn6:nd5d81',
        '__hsi': '7669830547535891057',
        'variables': jsonEncode(variables),
        'doc_id': docId,
      };

      final response = await executePost(uri, formData);
      return _parseGraphQLResponse(response.body);
    } catch (error) {
      debugPrint('Error fetching user story: $error');
      rethrow;
    }
  }

  InstagramStoriesResult _parseReelsTrayResponse(String body) {
    try {
      dynamic jsonData;

      // Handle the __a=1 format (compressed JSON after redirect)
      if (body.startsWith('for (;;);')) {
        jsonData = jsonDecode(body.substring(9));
      } else if (body.startsWith('{')) {
        jsonData = jsonDecode(body);
      } else {
        return const InstagramStoriesResult(stories: [], totalCount: 0);
      }

      if (jsonData == null) {
        return const InstagramStoriesResult(stories: [], totalCount: 0);
      }

      // Parse the reels_tray response
      final tray = jsonData['tray'] as List<dynamic>?;

      if (tray == null) {
        final reels = jsonData['reels'] as List<dynamic>?;
        if (reels == null) {
          return const InstagramStoriesResult(stories: [], totalCount: 0);
        }
        return _parseReelsList(reels);
      }

      return _parseReelsList(tray);
    } catch (e) {
      debugPrint('Error parsing stories response: $e');
      return const InstagramStoriesResult(stories: [], totalCount: 0);
    }
  }

  InstagramStoriesResult _parseReelsList(List<dynamic> reels) {
    final stories = <InstagramStory>[];

    for (final item in reels) {
      if (item is Map<String, dynamic>) {
        try {
          final story = _parseReelItem(item);
          if (story != null) {
            stories.add(story);
          }
        } catch (e) {
          debugPrint('Error parsing reel item: $e');
        }
      }
    }

    return InstagramStoriesResult(
      stories: stories,
      totalCount: stories.length,
    );
  }

  InstagramStory? _parseReelItem(Map<String, dynamic> item) {
    final user = item['user'] as Map<String, dynamic>?;
    if (user == null) return null;

    final userId = user['pk']?.toString() ?? user['id']?.toString() ?? '';
    final username = user['username']?.toString() ?? '';
    final profilePicUrl = user['profile_pic_url']?.toString();

    // Check for has_story explicitly, or infer from items/latest_reel_media
    final explicitHasStory = item['has_story'] as bool?;
    final items = item['items'] as List<dynamic>?;
    final latestReelMedia = item['latest_reel_media'];

    // Has story if: explicit flag is true, OR has items, OR latest_reel_media exists
    final hasStory = explicitHasStory == true ||
        (items != null && items.isNotEmpty) ||
        latestReelMedia != null;

    if (!hasStory) return null;

    List<StoryReelMedia>? parsedReelMedia;

    // Try to get story media from items array (GraphQL format) or latest_reel_media (REST format)
    if (items != null && items.isNotEmpty) {
      // Get the first item's media info
      final firstItem = items.first as Map<String, dynamic>;
      parsedReelMedia = [StoryReelMedia.fromJson(firstItem)];
    } else if (latestReelMedia is Map<String, dynamic>) {
      parsedReelMedia = [StoryReelMedia.fromJson(latestReelMedia)];
    }

    return InstagramStory(
      id: item['id']?.toString() ?? userId,
      userId: userId,
      username: username,
      profilePictureUrl: profilePicUrl,
      hasStory: hasStory,
      latestStoryReelMedia: parsedReelMedia,
    );
  }

  InstagramStoriesResult _parseGraphQLResponse(String body) {
    try {
      dynamic jsonData;

      if (body.startsWith('for (;;);')) {
        jsonData = jsonDecode(body.substring(9));
      } else if (body.startsWith('{')) {
        jsonData = jsonDecode(body);
      } else {
        return const InstagramStoriesResult(stories: [], totalCount: 0);
      }

      if (jsonData == null) {
        return const InstagramStoriesResult(stories: [], totalCount: 0);
      }

      final data = jsonData['data'] as Map<String, dynamic>?;
      if (data == null) {
        return const InstagramStoriesResult(stories: [], totalCount: 0);
      }

      // The GraphQL response wraps reels_media in an object: xdt_api__v1__feed__reels_media.reels_media
      final reelsMediaWrapper = data['xdt_api__v1__feed__reels_media'] as Map<String, dynamic>?;

      if (reelsMediaWrapper == null) {
        return const InstagramStoriesResult(stories: [], totalCount: 0);
      }

      final reelsMedia = reelsMediaWrapper['reels_media'] as List<dynamic>?;

      if (reelsMedia == null) {
        return const InstagramStoriesResult(stories: [], totalCount: 0);
      }

      return _parseReelsList(reelsMedia);
    } catch (e) {
      debugPrint('Error parsing GraphQL stories response: $e');
      return const InstagramStoriesResult(stories: [], totalCount: 0);
    }
  }
}
