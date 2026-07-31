class InstagramSession {
  InstagramSession({
    required this.cookies,
    required this.instagramUserId,
    this.username,
    this.profilePictureUrl,
    this.xIgWwwClaim,
    this.xWebSessionId,
    DateTime? capturedAt,
    this.lastValidatedAt,
  }) : capturedAt = capturedAt ?? DateTime.now();

  final Map<String, String> cookies;
  final String instagramUserId;
  final String? username;
  final String? profilePictureUrl;
  final String? xIgWwwClaim;
  final String? xWebSessionId;
  final DateTime capturedAt;
  final DateTime? lastValidatedAt;

  String? get sessionId => cookies['sessionid'];
  String? get csrfToken => cookies['csrftoken'];

  bool get hasRequiredCookies {
    return instagramUserId.isNotEmpty &&
        sessionId != null &&
        sessionId!.isNotEmpty &&
        csrfToken != null &&
        csrfToken!.isNotEmpty;
  }

  String get serializedCookieHeader {
    return cookies.entries
        .where((entry) => entry.value.isNotEmpty)
        .map((entry) => '${entry.key}=${entry.value}')
        .join('; ');
  }

  static InstagramSession? fromCookieMap(
    Map<String, String> cookies, {
    String? username,
  }) {
    final userId = cookies['ds_user_id'];
    if (userId == null || userId.isEmpty) {
      return null;
    }

    final session = InstagramSession(
      cookies: Map<String, String>.from(cookies),
      instagramUserId: userId,
      username: username,
    );

    return session.hasRequiredCookies ? session : null;
  }

  InstagramSession copyWith({
    Map<String, String>? cookies,
    String? instagramUserId,
    String? username,
    bool clearUsername = false,
    String? profilePictureUrl,
    bool clearProfilePictureUrl = false,
    String? xIgWwwClaim,
    bool clearXIgWwwClaim = false,
    String? xWebSessionId,
    bool clearXWebSessionId = false,
    DateTime? capturedAt,
    DateTime? lastValidatedAt,
  }) {
    return InstagramSession(
      cookies: cookies ?? this.cookies,
      instagramUserId: instagramUserId ?? this.instagramUserId,
      username: clearUsername ? null : username ?? this.username,
      profilePictureUrl: clearProfilePictureUrl
          ? null
          : profilePictureUrl ?? this.profilePictureUrl,
      xIgWwwClaim: clearXIgWwwClaim ? null : xIgWwwClaim ?? this.xIgWwwClaim,
      xWebSessionId:
          clearXWebSessionId ? null : xWebSessionId ?? this.xWebSessionId,
      capturedAt: capturedAt ?? this.capturedAt,
      lastValidatedAt: lastValidatedAt ?? this.lastValidatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'cookies': cookies,
      'instagramUserId': instagramUserId,
      'username': username,
      'profilePictureUrl': profilePictureUrl,
      'xIgWwwClaim': xIgWwwClaim,
      'xWebSessionId': xWebSessionId,
      'capturedAt': capturedAt.toIso8601String(),
      'lastValidatedAt': lastValidatedAt?.toIso8601String(),
    };
  }

  factory InstagramSession.fromJson(Map<String, dynamic> json) {
    return InstagramSession(
      cookies: Map<String, String>.from(
        (json['cookies'] as Map<dynamic, dynamic>? ?? <dynamic, dynamic>{})
            .map((key, value) => MapEntry(key.toString(), value.toString())),
      ),
      instagramUserId: json['instagramUserId']?.toString() ?? '',
      username: json['username']?.toString(),
      profilePictureUrl: json['profilePictureUrl']?.toString(),
      xIgWwwClaim: json['xIgWwwClaim']?.toString(),
      xWebSessionId: json['xWebSessionId']?.toString(),
      capturedAt: DateTime.tryParse(json['capturedAt']?.toString() ?? ''),
      lastValidatedAt:
          DateTime.tryParse(json['lastValidatedAt']?.toString() ?? ''),
    );
  }
}

enum InstagramSessionStatus {
  unknown,
  missing,
  valid,
  expired,
}

class InstagramSessionValidationResult {
  const InstagramSessionValidationResult({
    required this.status,
    this.session,
    this.message,
  });

  final InstagramSessionStatus status;
  final InstagramSession? session;
  final String? message;

  bool get isValid => status == InstagramSessionStatus.valid && session != null;
}

class InstagramRelationshipUser {
  const InstagramRelationshipUser({
    required this.instagramUserId,
    required this.username,
    required this.fullName,
    required this.profilePictureUrl,
    required this.isPrivate,
    required this.isVerified,
  });

  final String instagramUserId;
  final String username;
  final String? fullName;
  final String? profilePictureUrl;
  final bool isPrivate;
  final bool isVerified;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'instagramUserId': instagramUserId,
      'username': username,
      'fullName': fullName,
      'profilePictureUrl': profilePictureUrl,
      'isPrivate': isPrivate,
      'isVerified': isVerified,
    };
  }

  factory InstagramRelationshipUser.fromJson(Map<String, dynamic> json) {
    return InstagramRelationshipUser(
      instagramUserId: json['instagramUserId']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      fullName: json['fullName']?.toString(),
      profilePictureUrl: json['profilePictureUrl']?.toString(),
      isPrivate: json['isPrivate'] == true,
      isVerified: json['isVerified'] == true,
    );
  }
}

class InstagramRelationshipPage {
  const InstagramRelationshipPage({
    required this.users,
    required this.nextMaxId,
    required this.hasMore,
  });

  final List<InstagramRelationshipUser> users;
  final String? nextMaxId;
  final bool hasMore;
}
