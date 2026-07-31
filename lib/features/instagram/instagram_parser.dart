import 'dart:convert';

import '../../core/errors/app_exception.dart';
import 'instagram_models.dart';

class InstagramParser {
  static Map<String, dynamic> decodeJsonObject(String body) {
    final trimmed = body.trimLeft();
    if (trimmed.startsWith('<!DOCTYPE html') || trimmed.startsWith('<html')) {
      throw const AppException(
        AppExceptionType.unexpectedHtml,
        'Instagram returned HTML instead of JSON.',
      );
    }

    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        throw const AppException(
          AppExceptionType.schemaChanged,
          'Instagram returned a JSON payload that was not an object.',
        );
      }

      return decoded;
    } on FormatException catch (error, stackTrace) {
      throw AppException(
        AppExceptionType.malformedJson,
        'Instagram returned malformed JSON.',
        cause: error,
        stackTrace: stackTrace,
      );
    }
  }

  static InstagramSessionValidationResult parseValidationResponse(
    String body,
    InstagramSession session,
  ) {
    final json = decodeJsonObject(body);
    final user = _readMap(json['user']) ?? _readMap(json['viewer']);
    final status = _readString(json['status']);

    if (user == null && status != 'ok') {
      throw const AppException(
        AppExceptionType.schemaChanged,
        'Instagram session validation response was missing user data.',
      );
    }

    final updatedSession = session.copyWith(
      instagramUserId: _readString(user?['pk_id']) ??
          _readString(user?['pk']) ??
          _readString(user?['id']) ??
          session.instagramUserId,
      username: _readString(user?['username']) ?? session.username,
      profilePictureUrl: _readString(user?['profile_pic_url_hd']) ??
          _readString(user?['profile_pic_url']) ??
          session.profilePictureUrl,
      lastValidatedAt: DateTime.now(),
    );

    return InstagramSessionValidationResult(
      status: InstagramSessionStatus.valid,
      session: updatedSession,
    );
  }

  static InstagramRelationshipPage parseRelationshipPage(String body) {
    final json = decodeJsonObject(body);
    final rawUsers = json['users'];
    if (rawUsers is! List) {
      throw const AppException(
        AppExceptionType.schemaChanged,
        'Instagram relationship response was missing the users list.',
      );
    }

    final users = rawUsers
        .whereType<Map<dynamic, dynamic>>()
        .map(
          (rawUser) => parseRelationshipUser(Map<String, dynamic>.from(rawUser)),
        )
        .toList(growable: false);

    final nextMaxId = extractNextMaxId(json);
    final hasMore = extractHasMore(json, nextMaxId);

    return InstagramRelationshipPage(
      users: users,
      nextMaxId: nextMaxId,
      hasMore: hasMore,
    );
  }

  static InstagramRelationshipUser parseRelationshipUser(
    Map<String, dynamic> json,
  ) {
    final instagramUserId = _readString(json['pk_id']) ??
        _readString(json['pk']) ??
        _readString(json['id']);
    final username = _readString(json['username']);

    if (instagramUserId == null || instagramUserId.isEmpty) {
      throw const AppException(
        AppExceptionType.schemaChanged,
        'Instagram relationship user was missing an id.',
      );
    }

    if (username == null || username.isEmpty) {
      throw const AppException(
        AppExceptionType.schemaChanged,
        'Instagram relationship user was missing a username.',
      );
    }

    return InstagramRelationshipUser(
      instagramUserId: instagramUserId,
      username: username,
      fullName: _readString(json['full_name']),
      profilePictureUrl: _readProfilePictureUrl(json),
      isPrivate: _readBool(json['is_private']) ?? false,
      isVerified: _readBool(json['is_verified']) ?? false,
    );
  }

  static String? extractNextMaxId(Map<String, dynamic> json) {
    const possibleKeys = <String>[
      'next_max_id',
      'next_max_id_v2',
      'max_id',
      'next_cursor',
      'cursor',
    ];

    for (final key in possibleKeys) {
      final value = _readString(json[key]);
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }

    final pageInfo = _readMap(json['page_info']);
    final pageInfoCursor = _readString(pageInfo?['end_cursor']);
    if (pageInfoCursor != null && pageInfoCursor.isNotEmpty) {
      return pageInfoCursor;
    }

    return null;
  }

  static bool extractHasMore(Map<String, dynamic> json, String? nextMaxId) {
    final hasMore = _readBool(json['has_more']);
    if (hasMore != null) {
      return hasMore;
    }

    final bigList = _readBool(json['big_list']);
    if (bigList != null) {
      return bigList;
    }

    final pageInfo = _readMap(json['page_info']);
    final hasNextPage = _readBool(pageInfo?['has_next_page']);
    if (hasNextPage != null) {
      return hasNextPage;
    }

    return nextMaxId != null && nextMaxId.isNotEmpty;
  }

  static Map<String, dynamic>? _readMap(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }

    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    return null;
  }

  static String? _readString(dynamic value) {
    if (value == null) {
      return null;
    }

    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static String? _readProfilePictureUrl(Map<String, dynamic> json) {
    final directUrl = _readString(json['profile_pic_url']) ??
        _readString(json['profile_pic_url_hd']);
    if (directUrl != null) {
      return directUrl;
    }

    final hdInfo = _readMap(json['hd_profile_pic_url_info']);
    return _readString(hdInfo?['url']);
  }

  static bool? _readBool(dynamic value) {
    if (value is bool) {
      return value;
    }

    if (value is String) {
      if (value == 'true') {
        return true;
      }
      if (value == 'false') {
        return false;
      }
    }

    return null;
  }
}
