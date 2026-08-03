class InstagramStory {
  const InstagramStory({
    required this.id,
    required this.userId,
    required this.username,
    required this.profilePictureUrl,
    required this.hasStory,
    required this.latestStoryReelMedia,
  });

  final String id;
  final String userId;
  final String username;
  final String? profilePictureUrl;
  final bool hasStory;
  final List<StoryReelMedia>? latestStoryReelMedia;

  factory InstagramStory.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>?;
    final reel = json['latest_story_reel_media'] as Map<String, dynamic>?;

    List<StoryReelMedia>? reelMedia;
    if (reel != null) {
      reelMedia = [StoryReelMedia.fromJson(reel)];
    }

    return InstagramStory(
      id: user?['id']?.toString() ?? '',
      userId: user?['id']?.toString() ?? '',
      username: user?['username']?.toString() ?? '',
      profilePictureUrl: user?['profile_pic_url']?.toString(),
      hasStory: json['has_story'] as bool? ?? false,
      latestStoryReelMedia: reelMedia,
    );
  }
}

class StoryReelMedia {
  const StoryReelMedia({
    required this.id,
    required this.mediaUrl,
    required this.thumbnailUrl,
    required this.typename,
    required this.expiringAt,
    this.isVideo = false,
  });

  final String id;
  final String mediaUrl;
  final String thumbnailUrl;
  final String typename;
  final int expiringAt;
  final bool isVideo;

  factory StoryReelMedia.fromJson(Map<String, dynamic> json) {
    final imageVersions2 = json['image_versions2'] as Map<String, dynamic>?;
    final videoVersions = json['video_versions'] as List<dynamic>?;

    String mediaUrl = '';
    bool isVideo = false;

    if (videoVersions != null && videoVersions.isNotEmpty) {
      isVideo = true;
      final video = videoVersions.first as Map<String, dynamic>;
      mediaUrl = video['url']?.toString() ?? '';
    } else if (imageVersions2 != null) {
      final candidates = imageVersions2['candidates'] as List<dynamic>?;
      if (candidates != null && candidates.isNotEmpty) {
        mediaUrl = candidates.first['url']?.toString() ?? '';
      }
    }

    return StoryReelMedia(
      id: json['id']?.toString() ?? '',
      mediaUrl: mediaUrl,
      thumbnailUrl: json['thumbnail_url']?.toString() ?? mediaUrl,
      typename: json['__typename']?.toString() ?? '',
      expiringAt: json['expiring_at'] as int? ?? 0,
      isVideo: isVideo,
    );
  }
}

class InstagramStoriesResult {
  const InstagramStoriesResult({
    required this.stories,
    this.totalCount = 0,
  });

  final List<InstagramStory> stories;
  final int totalCount;
}
