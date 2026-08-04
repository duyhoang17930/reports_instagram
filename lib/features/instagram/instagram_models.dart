class InstagramSession {
  InstagramSession({
    required this.cookies,
    required this.instagramUserId,
    this.username,
    this.profilePictureUrl,
    this.browserUserAgent,
    this.secChUa,
    this.secChUaMobile,
    this.secChUaPlatform,
    this.xIgWwwClaim,
    this.xWebSessionId,
    this.fbDtsg,
    this.jazoest,
    this.lsd,
    DateTime? capturedAt,
    this.lastValidatedAt,
  }) : capturedAt = capturedAt ?? DateTime.now();

  final Map<String, String> cookies;
  final String instagramUserId;
  final String? username;
  final String? profilePictureUrl;
  final String? browserUserAgent;
  final String? secChUa;
  final String? secChUaMobile;
  final String? secChUaPlatform;
  final String? xIgWwwClaim;
  final String? xWebSessionId;
  final String? fbDtsg;
  final String? jazoest;
  final String? lsd;
  final DateTime capturedAt;
  final DateTime? lastValidatedAt;

  String? get sessionId => cookies['sessionid'];
  String? get csrfToken => cookies['csrftoken'];
  String? get dsUserId => cookies['ds_user_id'];

  bool get hasSessionId => sessionId != null && sessionId!.isNotEmpty;
  bool get hasCsrfToken => csrfToken != null && csrfToken!.isNotEmpty;
  bool get hasDsUserId => dsUserId != null && dsUserId!.isNotEmpty;

  Map<String, bool> get requiredCookiePresence => <String, bool>{
    'sessionid': hasSessionId,
    'csrftoken': hasCsrfToken,
    'ds_user_id': hasDsUserId,
  };

  String get requiredCookiePresenceSummary {
    return requiredCookiePresence.entries
        .map((entry) => '${entry.key}: ${entry.value ? 'present' : 'missing'}')
        .join(', ');
  }

  bool get hasRequiredCookies {
    return instagramUserId.isNotEmpty &&
        hasSessionId &&
        hasCsrfToken &&
        hasDsUserId;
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
    String? browserUserAgent,
    String? secChUa,
    String? secChUaMobile,
    String? secChUaPlatform,
  }) {
    final userId = cookies['ds_user_id'];
    if (userId == null || userId.isEmpty) {
      return null;
    }

    final session = InstagramSession(
      cookies: Map<String, String>.from(cookies),
      instagramUserId: userId,
      username: username,
      browserUserAgent: browserUserAgent,
      secChUa: secChUa,
      secChUaMobile: secChUaMobile,
      secChUaPlatform: secChUaPlatform,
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
    String? browserUserAgent,
    bool clearBrowserUserAgent = false,
    String? secChUa,
    bool clearSecChUa = false,
    String? secChUaMobile,
    bool clearSecChUaMobile = false,
    String? secChUaPlatform,
    bool clearSecChUaPlatform = false,
    String? xIgWwwClaim,
    bool clearXIgWwwClaim = false,
    String? xWebSessionId,
    bool clearXWebSessionId = false,
    String? fbDtsg,
    bool clearFbDtsg = false,
    String? jazoest,
    bool clearJazoest = false,
    String? lsd,
    bool clearLsd = false,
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
      browserUserAgent: clearBrowserUserAgent
          ? null
          : browserUserAgent ?? this.browserUserAgent,
      secChUa: clearSecChUa ? null : secChUa ?? this.secChUa,
      secChUaMobile: clearSecChUaMobile
          ? null
          : secChUaMobile ?? this.secChUaMobile,
      secChUaPlatform: clearSecChUaPlatform
          ? null
          : secChUaPlatform ?? this.secChUaPlatform,
      xIgWwwClaim: clearXIgWwwClaim ? null : xIgWwwClaim ?? this.xIgWwwClaim,
      xWebSessionId: clearXWebSessionId
          ? null
          : xWebSessionId ?? this.xWebSessionId,
      fbDtsg: clearFbDtsg ? null : fbDtsg ?? this.fbDtsg,
      jazoest: clearJazoest ? null : jazoest ?? this.jazoest,
      lsd: clearLsd ? null : lsd ?? this.lsd,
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
      'browserUserAgent': browserUserAgent,
      'secChUa': secChUa,
      'secChUaMobile': secChUaMobile,
      'secChUaPlatform': secChUaPlatform,
      'xIgWwwClaim': xIgWwwClaim,
      'xWebSessionId': xWebSessionId,
      'fbDtsg': fbDtsg,
      'jazoest': jazoest,
      'lsd': lsd,
      'capturedAt': capturedAt.toIso8601String(),
      'lastValidatedAt': lastValidatedAt?.toIso8601String(),
    };
  }

  factory InstagramSession.fromJson(Map<String, dynamic> json) {
    return InstagramSession(
      cookies: Map<String, String>.from(
        (json['cookies'] as Map<dynamic, dynamic>? ?? <dynamic, dynamic>{}).map(
          (key, value) => MapEntry(key.toString(), value.toString()),
        ),
      ),
      instagramUserId: json['instagramUserId']?.toString() ?? '',
      username: json['username']?.toString(),
      profilePictureUrl: json['profilePictureUrl']?.toString(),
      browserUserAgent: json['browserUserAgent']?.toString(),
      secChUa: json['secChUa']?.toString(),
      secChUaMobile: json['secChUaMobile']?.toString(),
      secChUaPlatform: json['secChUaPlatform']?.toString(),
      xIgWwwClaim: json['xIgWwwClaim']?.toString(),
      xWebSessionId: json['xWebSessionId']?.toString(),
      fbDtsg: json['fbDtsg']?.toString(),
      jazoest: json['jazoest']?.toString(),
      lsd: json['lsd']?.toString(),
      capturedAt: DateTime.tryParse(json['capturedAt']?.toString() ?? ''),
      lastValidatedAt: DateTime.tryParse(
        json['lastValidatedAt']?.toString() ?? '',
      ),
    );
  }
}

enum InstagramSessionStatus { unknown, missing, valid, expired }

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
