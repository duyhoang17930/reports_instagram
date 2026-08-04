import 'package:flutter/foundation.dart';

class InstagramUserProfile {
  const InstagramUserProfile({
    required this.pk,
    required this.username,
    required this.fullName,
    required this.profilePicUrl,
    required this.hdProfilePicUrl,
    required this.followerCount,
    required this.followingCount,
    required this.mediaCount,
    required this.isPrivate,
    required this.isVerified,
    required this.bio,
    required this.hasStory,
    this.profilePicId,
  });

  final String pk;
  final String username;
  final String? fullName;
  final String profilePicUrl;
  final String? hdProfilePicUrl;
  final int followerCount;
  final int followingCount;
  final int mediaCount;
  final bool isPrivate;
  final bool isVerified;
  final String? bio;
  final bool hasStory;
  final String? profilePicId;

  factory InstagramUserProfile.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>?;
    if (user == null) {
      // Return empty profile instead of throwing
      debugPrint('InstagramUserProfile.fromJson: user is null, json keys: ${json.keys}');
      return const InstagramUserProfile(
        pk: '',
        username: '',
        fullName: null,
        profilePicUrl: '',
        hdProfilePicUrl: null,
        followerCount: 0,
        followingCount: 0,
        mediaCount: 0,
        isPrivate: false,
        isVerified: false,
        bio: null,
        hasStory: false,
        profilePicId: null,
      );
    }

    final hdPic = user['hd_profile_pic_url_info'] as Map<String, dynamic>?;
    final latestReel = user['latest_reel_media'];

    return InstagramUserProfile(
      pk: user['pk']?.toString() ?? '',
      username: user['username']?.toString() ?? '',
      fullName: user['full_name']?.toString(),
      profilePicUrl: user['profile_pic_url']?.toString() ?? '',
      hdProfilePicUrl: hdPic?['url']?.toString(),
      followerCount: user['follower_count'] as int? ?? 0,
      followingCount: user['following_count'] as int? ?? 0,
      mediaCount: user['media_count'] as int? ?? 0,
      isPrivate: user['is_private'] as bool? ?? false,
      isVerified: user['is_verified'] as bool? ?? false,
      bio: user['biography']?.toString(),
      hasStory: latestReel != null,
      profilePicId: user['profile_pic_id']?.toString(),
    );
  }
}
