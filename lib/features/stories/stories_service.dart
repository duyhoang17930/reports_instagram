import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../instagram/instagram_client.dart';
import '../instagram/instagram_models.dart';
import 'story_models.dart';

class StoriesService {
  /// Fetches stories using the browser-based approach
  /// This method queries stories for a list of user IDs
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
      // This is the endpoint Instagram uses for stories tray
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
        // Try alternate format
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

    // Check if user has a story
    final hasStory = item['has_story'] as bool? ?? false;

    if (!hasStory) return null;

    // Get latest story reel media
    List<StoryReelMedia>? latestReelMedia;
    final reelMedia = item['latest_reel_media'] as Map<String, dynamic>?;
    if (reelMedia != null) {
      latestReelMedia = [StoryReelMedia.fromJson(reelMedia)];
    }

    return InstagramStory(
      id: item['id']?.toString() ?? userId,
      userId: userId,
      username: username,
      profilePictureUrl: profilePicUrl,
      hasStory: hasStory,
      latestStoryReelMedia: latestReelMedia,
    );
  }

  /// Alternative method using the GraphQL endpoint
  Future<InstagramStoriesResult> fetchStoriesViaGraphQL({
    required InstagramSession session,
    required InstagramBrowserRequestExecutor executeGet,
    required List<String> userIds,
  }) async {
    if (userIds.isEmpty) {
      return const InstagramStoriesResult(stories: [], totalCount: 0);
    }

    try {
      final variables = {
        'reel_ids_arr': userIds.take(50).toList(),
        '__relay_internal__pv__PolarisCommunityNoteStoriesLabelEnabledrelayprovider': true,
      };

      final docId = '27620632657555742';

      // Build query string for GET request
      final queryParams = <String, String>{
        'variables': jsonEncode(variables),
        'doc_id': docId,
      };

      final graphQlUri = Uri.parse(
        'https://www.instagram.com/graphql/query/',
      ).replace(queryParameters: queryParams);

      final response = await executeGet(graphQlUri);
      return _parseGraphQLResponse(response.body);
    } catch (error) {
      debugPrint('Error fetching stories via GraphQL: $error');
      rethrow;
    }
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

      // Try to find reels_media in the response
      final data = jsonData['data'] as Map<String, dynamic>?;
      if (data == null) {
        return const InstagramStoriesResult(stories: [], totalCount: 0);
      }

      // Look for xdt_api__v1__feed__reels_media
      final reelsMedia = data['xdt_api__v1__feed__reels_media'] as List<dynamic>?;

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
