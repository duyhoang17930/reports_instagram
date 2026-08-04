import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../instagram/instagram_client.dart';
import '../instagram/instagram_models.dart';
import '../profile/profile_models.dart';
import 'story_models.dart';

/// Result from fetching user avatar and username via wbloks endpoint
/// Result from fetching user account edit data
class AccountEditDataResult {
  final String? username;
  final String? firstName;
  final String? lastName;
  final String? email;
  final String? phoneNumber;
  final String? birthday;
  final String? biography;

  const AccountEditDataResult({
    this.username,
    this.firstName,
    this.lastName,
    this.email,
    this.phoneNumber,
    this.birthday,
    this.biography,
  });
}

class AboutThisAccountResult {
  final String? avatarUrl;
  final String? username;

  const AboutThisAccountResult({
    this.avatarUrl,
    this.username,
  });
}

class StoriesService {
  /// Fetches user avatar and username using the wbloks "about this account" endpoint
  /// If executeJavascript is provided, uses JavaScript evaluation in WebView context
  Future<AboutThisAccountResult> fetchAboutThisAccount({
    required InstagramSession session,
    required String targetUserId,
    Map<String, String> formTokens = const {},
    required Future<InstagramTransportResponse> Function(Uri, Map<String, String>) executePost,
    Future<String?> Function(String)? executeJavascript,
  }) async {
    // Try JavaScript approach first if available
    if (executeJavascript != null) {
      try {
        final jsSource = '''
(async () => {
  const body = new URLSearchParams({
    "__d": "www",
    "__user": "0",
    "__a": "1",
    "__req": "1f",
    "__hs": "20669.HYP:instagram_web_pkg.2.1...0",
    "dpr": "1",
    "__ccg": "EXCELLENT",
    "params": JSON.stringify({
      "referer_type": "ProfileUsername",
      "target_user_id": "$targetUserId"
    })
  });

  const response = await fetch(
    "/async/wbloks/fetch/?appid=com.bloks.www.ig.about_this_account&type=app&__bkv=57fe547e0bf0d4e59a0ad87762fd497336098278be43f3dd06ec4ffed5048194",
    {
      method: "POST",
      credentials: "include",
      headers: {
        "content-type": "application/x-www-form-urlencoded;charset=UTF-8"
      },
      body: body.toString()
    }
  );

  return await response.text();
})();
''';
        final result = await executeJavascript(jsSource);
        if (result != null && result.isNotEmpty) {
          debugPrint('AboutThisAccount via JS: ${result.substring(0, result.length > 200 ? 200 : result.length)}...');
          return _parseAboutThisAccountResponse(result);
        }
      } catch (e) {
        debugPrint('JavaScript AboutThisAccount fetch failed, trying POST: $e');
        // Fall through to POST approach
      }
    }

    // Fall back to POST approach
    try {
      final uri = Uri.parse(
        'https://www.instagram.com/async/wbloks/fetch/?appid=com.bloks.www.ig.about_this_account&type=app&__bkv=57fe547e0bf0d4e59a0ad87762fd497336098278be43f3dd06ec4ffed5048194',
      );

      // Build the __dyn parameter (simplified from actual request)
      const dyn = '7xeUjG1mxu1syaxG4Vp41twpUnwgU7SbzEdF8vyUco2qwJyEiw50x609vCwjE1EEc87m0yE462mcw5Mx62G5UswoEcE7O2l0Fwqo5W1yw9O1lwxwQzXwae4UaEW2G0AEco5G0zK5o4q0HU1wEbUGdwtUeo9UaQ0Lo6-bwHwKG6Ufk0zU8oC1IwjUpwlAcwBwUQp1yU426V89F8uwm8jxK1mwa6bBK4o16UsxWawOwi84q2i1cweW3m9J0';

      // Build __csr parameter
      const csr = 'grE529nYZhcQHA5nuyNiiSizt255blyGKlh1dijq8YznkSXj_8GOqXAuqmL-9m-KAharaln9ncAtYOmO8CKmh_y-_Gfp5yQCTBWx3KLqrqFA_aiiKqbBp5J3FakwyECmdBWHDAUkAggglxy5bhDxqfCBUjADij_gnhvGegnmrXUSHFyonVuh6HAxjyaCzVVFk-VolDZ2EmiKbyqG5oKbGmu8AF92k749g05uC04r80Gy021G00TN85-1gU0SDwCwb2zN2xd1re0p9xq0gF0po1pEgx208pw1xMw2iwam7o30xq1sa0ma1mwj8K5xkES0ji8gho1pU5e8o2wxq5Bfo4-1Uw8qhx2tkm0d2wlk0zpo04iu041E0etOwkUK3a482lo090A0BEza0hK';

      // Build __hsdp parameter
      const hsdp = 'g4wKwhSwwzUCD8abOh3uJV2Ag9PFgiABl5OQBnUT7F8Nchff85O2ik2hU98gxqcP481NwHwvku1LybzEjogAx25AkK22aAG0HUvy86S4oe-5U8Eeouz84K3u3O2W4E8o7a0PobefUbE6O3a0Xo1GEao3Nw2Q80pTwae0uK682lw6ewam0yEMM0P-fw5aBU1BE2Kg0ZO0te7Uow2l9K79Gl0';

      // Build __hblp parameter
      const hblp = '4wZwn8eUC7Eqy846bxi4pkFvxibzo4u2lal7CzlCCh8y8zp7KEa8hg4GfAxieyE4e252awgUHiDt7hmUpBh8gxe8AUiKmUBdabwMDgyazo_wPUsG8wSCzUvx62G4fxl1Km5Gx-7EO326k5ECiaCwTAzFopUyu26eG9zo4y5Uy1MBGibwxgG9y8TAwXwjouwOg9U2GxC0wo6u19BK1IwFwf60qu19xu1Bwo8swjU0SK1zw8e0rq0EU1WUowoEcE3Hwaa1twhU5m2ybz31mQm16w8C0J81C8-1fweKEKnwSxu0zof87O0HA0MEowaS0qu11g6u14whU3nwrAq5UlG1Ow921bwn8my8rU6CrxOqBg';

      // Build __sjsp parameter
      const sjsp = 'g4wF1kcmwwzyWswEL94dWTAah0DeB1ailknbilvzsuAz642yEwaE9lwAx25E1Ko4-';

      // Encode params as JSON - target_user_id is now a separate parameter
      final paramsJson = jsonEncode({
        'referer_type': 'ProfileUsername',
        'target_user_id': targetUserId,
      });

      final formData = <String, String>{
        '__d': 'www',
        '__user': '0',
        '__a': '1',
        '__req': '1f',
        '__hs': '20669.HYP:instagram_web_pkg.2.1...0',
        'dpr': '1',
        '__ccg': 'EXCELLENT',
        '__rev': '1044387223',
        '__s': '80383a:c56esk:g3c51l',
        '__hsi': '7670000388535332464',
        '__dyn': dyn,
        '__csr': csr,
        '__hsdp': hsdp,
        '__hblp': hblp,
        '__sjsp': sjsp,
        '__comet_req': '7',
        // Use formTokens from browser transport (extracted from Instagram page)
        'fb_dtsg': formTokens['fb_dtsg'] ?? '',
        'jazoest': formTokens['jazoest'] ?? '26332',
        'lsd': formTokens['lsd'] ?? '',
        '__spin_r': '1044387223',
        '__spin_b': 'trunk',
        // Use Unix timestamp in seconds (not milliseconds)
        '__spin_t': (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString(),
        '__crn': 'comet.igweb.PolarisProfilePostsTabRoute',
        'params': paramsJson,
      };

      debugPrint('AboutThisAccount: targetUserId=$targetUserId, fbDtsg=${formTokens['fb_dtsg']}, jazoest=${formTokens['jazoest']}, lsd=${formTokens['lsd']}');

      final response = await executePost(uri, formData);

      debugPrint('AboutThisAccount HTTP: ${response.statusCode}');
      debugPrint('AboutThisAccount body: ${response.body.substring(0, response.body.length > 500 ? 500 : response.body.length)}');

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError('AboutThisAccount request failed: HTTP ${response.statusCode}');
      }

      // Check for Instagram API error in response body
      final responseBody = response.body;
      if (responseBody.contains('"error"') && responseBody.contains('"errorDescription"')) {
        // Extract error info from the response
        final errorMatch = RegExp(r'"error":(\d+)').firstMatch(responseBody);
        final errorDescMatch = RegExp(r'"errorDescription":"([^"]*)"').firstMatch(responseBody);
        final errorCode = errorMatch?.group(1) ?? 'unknown';
        final errorDesc = errorDescMatch?.group(1) ?? 'Unknown error';
        throw StateError('Instagram API error $errorCode: $errorDesc');
      }

      return _parseAboutThisAccountResponse(responseBody);
    } catch (error) {
      debugPrint('Error fetching about this account: $error');
      rethrow;
    }
  }

  /// Fetches user account edit data from Instagram's web_form_data endpoint
  /// This provides username, email, birthday, and other account information
  Future<AccountEditDataResult> fetchAccountEditData({
    required InstagramSession session,
    required Future<InstagramTransportResponse> Function(Uri) executeGet,
  }) async {
    try {
      final uri = Uri.parse(
        'https://www.instagram.com/api/v1/accounts/edit/web_form_data/',
      );

      final response = await executeGet(uri);

      debugPrint('AccountEditData HTTP: ${response.statusCode}');
      debugPrint('AccountEditData body: ${response.body.substring(0, response.body.length > 500 ? 500 : response.body.length)}');

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError('AccountEditData request failed: HTTP ${response.statusCode}');
      }

      return _parseAccountEditDataResponse(response.body);
    } catch (error) {
      debugPrint('Error fetching account edit data: $error');
      rethrow;
    }
  }

  AccountEditDataResult _parseAccountEditDataResponse(String body) {
    try {
      final jsonData = jsonDecode(body) as Map<String, dynamic>;

      if (jsonData['status'] != 'ok') {
        debugPrint('AccountEditData: status is not ok');
        return const AccountEditDataResult();
      }

      final formData = jsonData['form_data'] as Map<String, dynamic>?;
      if (formData == null) {
        debugPrint('AccountEditData: no form_data');
        return const AccountEditDataResult();
      }

      return AccountEditDataResult(
        username: formData['username']?.toString(),
        firstName: formData['first_name']?.toString(),
        lastName: formData['last_name']?.toString(),
        email: formData['email']?.toString(),
        phoneNumber: formData['phone_number']?.toString(),
        birthday: formData['birthday']?.toString(),
        biography: formData['biography']?.toString(),
      );
    } catch (e) {
      debugPrint('Error parsing account edit data response: $e');
      return const AccountEditDataResult();
    }
  }

  AboutThisAccountResult _parseAboutThisAccountResponse(String body) {
    try {
      dynamic jsonData;

      if (body.startsWith('for (;;);')) {
        jsonData = jsonDecode(body.substring(9));
      } else if (body.startsWith('{')) {
        jsonData = jsonDecode(body);
      } else {
        debugPrint('AboutThisAccount: invalid response format');
        return const AboutThisAccountResult();
      }

      if (jsonData == null) {
        return const AboutThisAccountResult();
      }

      // Navigate to the tree structure to find avatar and username
      // Path: payload -> layout -> bloks_payload -> tree -> bk.components.screen.Wrapper
      final payload = jsonData['payload'] as Map<String, dynamic>?;
      if (payload == null) {
        debugPrint('AboutThisAccount: no payload');
        return const AboutThisAccountResult();
      }

      final layout = payload['layout'] as Map<String, dynamic>?;
      if (layout == null) {
        debugPrint('AboutThisAccount: no layout');
        return const AboutThisAccountResult();
      }

      final bloksPayload = layout['bloks_payload'] as Map<String, dynamic>?;
      if (bloksPayload == null) {
        debugPrint('AboutThisAccount: no bloks_payload');
        return const AboutThisAccountResult();
      }

      final tree = bloksPayload['tree'] as Map<String, dynamic>?;
      if (tree == null) {
        debugPrint('AboutThisAccount: no tree');
        return const AboutThisAccountResult();
      }

      // Navigate to the wrapper content
      final wrapper = tree['bk.components.screen.Wrapper'] as Map<String, dynamic>?;
      if (wrapper == null) {
        debugPrint('AboutThisAccount: no Wrapper');
        return const AboutThisAccountResult();
      }

      final wrapperContent = wrapper['content'] as Map<String, dynamic>?;
      if (wrapperContent == null) {
        debugPrint('AboutThisAccount: no Wrapper content');
        return const AboutThisAccountResult();
      }

      final flexbox = wrapperContent['bk.components.Flexbox'] as Map<String, dynamic>?;
      if (flexbox == null) {
        debugPrint('AboutThisAccount: no Flexbox');
        return const AboutThisAccountResult();
      }

      final children = flexbox['children'] as List<dynamic>?;
      if (children == null || children.isEmpty) {
        debugPrint('AboutThisAccount: no children');
        return const AboutThisAccountResult();
      }

      String? avatarUrl;
      String? username;

      // First child is usually the avatar Collection
      for (final child in children) {
        if (child is! Map<String, dynamic>) continue;

        // Check for Collection (avatar)
        final collection = child['bk.components.Collection'];
        if (collection is Map<String, dynamic>) {
          avatarUrl = _findAvatarInCollection(collection);
          if (avatarUrl != null) {
            debugPrint('AboutThisAccount: found avatar: $avatarUrl');
          }
        }

        // Check for username in Flexbox
        final flexChild = child['bk.components.Flexbox'];
        if (flexChild is Map<String, dynamic>) {
          username = _findUsernameInFlexbox(flexChild);
          if (username != null) {
            debugPrint('AboutThisAccount: found username: $username');
          }
        }
      }

      return AboutThisAccountResult(
        avatarUrl: avatarUrl,
        username: username,
      );
    } catch (e) {
      debugPrint('Error parsing AboutThisAccount response: $e');
      return const AboutThisAccountResult();
    }
  }

  String? _findAvatarInCollection(Map<String, dynamic> collection) {
    final collectionChildren = collection['children'] as List<dynamic>?;
    if (collectionChildren == null) return null;

    for (final colChild in collectionChildren) {
      if (colChild is! Map<String, dynamic>) continue;

      final flex1 = colChild['bk.components.Flexbox'];
      if (flex1 is! Map<String, dynamic>) continue;

      final flex1Children = flex1['children'] as List<dynamic>?;
      if (flex1Children == null) continue;

      for (final flex1Child in flex1Children) {
        if (flex1Child is! Map<String, dynamic>) continue;

        final flex2 = flex1Child['bk.components.Flexbox'];
        if (flex2 is! Map<String, dynamic>) continue;

        final flex2Children = flex2['children'] as List<dynamic>?;
        if (flex2Children == null) continue;

        for (final flex2Child in flex2Children) {
          if (flex2Child is! Map<String, dynamic>) continue;

          final flex3 = flex2Child['bk.components.Flexbox'];
          if (flex3 is! Map<String, dynamic>) continue;

          final flex3Children = flex3['children'] as List<dynamic>?;
          if (flex3Children == null) continue;

          for (final flex3Child in flex3Children) {
            if (flex3Child is! Map<String, dynamic>) continue;

            final image = flex3Child['bk.components.Image'];
            if (image is Map<String, dynamic>) {
              return image['url']?.toString();
            }
          }
        }
      }
    }

    return null;
  }

  String? _findUsernameInFlexbox(Map<String, dynamic> flexbox) {
    final flexChildren = flexbox['children'] as List<dynamic>?;
    if (flexChildren == null) return null;

    for (final child in flexChildren) {
      if (child is! Map<String, dynamic>) continue;

      final flexInner = child['bk.components.Flexbox'];
      if (flexInner is! Map<String, dynamic>) continue;

      final flexInnerChildren = flexInner['children'] as List<dynamic>?;
      if (flexInnerChildren == null) continue;

      for (final innerChild in flexInnerChildren) {
        if (innerChild is! Map<String, dynamic>) continue;

        final text = innerChild['bk.components.Text'];
        if (text is Map<String, dynamic>) {
          return text['text']?.toString();
        }
      }
    }

    return null;
  }

  /// Fetches user profile data using GraphQL query
  /// If executeJavascript is provided, uses JavaScript evaluation in WebView context
  /// which automatically includes Instagram's tokens and cookies.
  Future<InstagramUserProfile> fetchUserProfile({
    required InstagramSession session,
    required Future<InstagramTransportResponse> Function(Uri, Map<String, String>) executePost,
    Future<String?> Function(String)? executeJavascript,
  }) async {
    // Try JavaScript approach first if available
    if (executeJavascript != null) {
      try {
        final userId = session.instagramUserId;
        final jsSource = '''
(async () => {
  const body = new URLSearchParams({
    "av": "$userId",
    "__d": "www",
    "__user": "0",
    "__a": "1",
    "__req": "1f",
    "dpr": "1",
    "__ccg": "EXCELLENT",
    "variables": JSON.stringify({
      "enable_integrity_filters": true,
      "id": "$userId",
      "__relay_internal__pv__PolarisCannesGuardianExperienceEnabledrelayprovider": true,
      "__relay_internal__pv__PolarisCASB976ProfileEnabledrelayprovider": false,
      "__relay_internal__pv__PolarisWebSchoolsEnabledrelayprovider": false,
      "__relay_internal__pv__PolarisRepostsConsumptionEnabledrelayprovider": true,
      "__relay_internal__pv__PolarisShortDramaEnabledrelayprovider": false,
      "__relay_internal__pv__PolarisLongformEnabledrelayprovider": false
    }),
    "doc_id": "37354402187538639"
  });

  const response = await fetch("/api/graphql/", {
    method: "POST",
    credentials: "include",
    headers: {
      "content-type": "application/x-www-form-urlencoded;charset=UTF-8"
    },
    body: body.toString()
  });

  return await response.text();
})();
''';
        final result = await executeJavascript(jsSource);
        if (result != null && result.isNotEmpty) {
          debugPrint('Profile via JS: ${result.substring(0, result.length > 200 ? 200 : result.length)}...');
          return _parseProfileResponse(result);
        }
      } catch (e) {
        debugPrint('JavaScript profile fetch failed, trying POST: $e');
        // Fall through to POST approach
      }
    }

    // Fall back to POST approach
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

      // Check for Instagram API error first
      if (jsonData is Map<String, dynamic> && jsonData['error'] != null) {
        final errorCode = jsonData['error'];
        final errorDesc = jsonData['errorDescription'] ?? jsonData['errorSummary'] ?? 'Unknown error';
        throw StateError('Instagram API error $errorCode: $errorDesc');
      }

      debugPrint('Profile response top-level keys: ${(jsonData as Map<String, dynamic>).keys.toList()}');

      // GraphQL responses wrap data in a "data" object
      if (jsonData is Map<String, dynamic> && jsonData.containsKey('data')) {
        final data = jsonData['data'] as Map<String, dynamic>?;
        if (data != null) {
          debugPrint('Profile response data keys: ${data.keys.toList()}');
          jsonData = data;
        }
      }

      // Try to find user data in common locations
      if (jsonData is Map<String, dynamic>) {
        // Try direct "user" key
        if (jsonData.containsKey('user')) {
          return InstagramUserProfile.fromJson(jsonData);
        }
        // Try "xdt_viewer" which contains current user data
        if (jsonData.containsKey('xdt_viewer')) {
          final viewer = jsonData['xdt_viewer'] as Map<String, dynamic>?;
          if (viewer != null) {
            return InstagramUserProfile.fromJson({'user': viewer});
          }
        }
        // Try "data" inside data (nested)
        if (jsonData.containsKey('data')) {
          final nestedData = jsonData['data'] as Map<String, dynamic>?;
          if (nestedData != null && nestedData.containsKey('user')) {
            return InstagramUserProfile.fromJson(nestedData);
          }
        }
      }

      return InstagramUserProfile.fromJson(jsonData);
    } catch (e) {
      debugPrint('Error parsing profile response: $e');
      rethrow;
    }
  }

  /// Fetches stories for a list of user IDs using GraphQL POST
  Future<InstagramStoriesResult> fetchStoriesForUsers({
    required InstagramSession session,
    required Future<InstagramTransportResponse> Function(Uri, Map<String, String>) executePost,
    required List<String> userIds,
  }) async {
    if (userIds.isEmpty) {
      return const InstagramStoriesResult(stories: [], totalCount: 0);
    }

    try {
      final uri = Uri.parse('https://www.instagram.com/graphql/query/');

      debugPrint('Stories query: requesting stories for ${userIds.length} users: $userIds');

      final variables = {
        'reel_ids_arr': userIds,
        '__relay_internal__pv__PolarisCommunityNoteStoriesLabelEnabledrelayprovider': true,
      };

      final docId = '27620632657555742';

      final formData = <String, String>{
        'av': session.instagramUserId,
        '__d': 'www',
        '__user': '0',
        '__a': '1',
        '__req': '13',
        'dpr': '1',
        '__ccg': 'EXCELLENT',
        'fb_api_caller_class': 'RelayModern',
        'fb_api_req_friendly_name': 'PolarisStoriesV3ReelPageStandaloneQuery',
        'server_timestamps': 'true',
        'variables': jsonEncode(variables),
        'doc_id': docId,
      };

      final response = await executePost(uri, formData);

      debugPrint('Following stories HTTP: ${response.statusCode}');
      debugPrint('Following stories body: ${response.body}');

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError('Following stories request failed: HTTP ${response.statusCode}');
      }

      return _parseGraphQLResponse(response.body);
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
        '__req': '13',
        'dpr': '1',
        '__ccg': 'EXCELLENT',
        'fb_api_caller_class': 'RelayModern',
        'fb_api_req_friendly_name': 'PolarisStoriesV3ReelPageStandaloneQuery',
        'server_timestamps': 'true',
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
    if (user == null) {
      debugPrint('Reel parse: no user in item, keys: ${item.keys}');
      return null;
    }

    final userId = user['pk']?.toString() ?? user['id']?.toString() ?? '';
    final username = user['username']?.toString() ?? '';
    final profilePicUrl = user['profile_pic_url']?.toString();

    // Check for has_story explicitly, or infer from items/latest_reel_media
    final explicitHasStory = item['has_story'] as bool?;
    final items = item['items'] as List<dynamic>?;
    final latestReelMedia = item['latest_reel_media'];

    debugPrint('Reel parse: user=$username, has_story=$explicitHasStory, items=${items?.length}, latestReelMedia=$latestReelMedia');

    // Has story if: explicit flag is true, OR has items, OR latest_reel_media exists
    final hasStory = explicitHasStory == true ||
        (items != null && items.isNotEmpty) ||
        latestReelMedia != null;

    if (!hasStory) {
      debugPrint('Reel parse: no story for $username');
      return null;
    }

    List<StoryReelMedia>? parsedReelMedia;

    // Parse all story items from the items array (GraphQL format)
    // latest_reel_media is a timestamp, not a media object, so we only check for items
    if (items != null && items.isNotEmpty) {
      debugPrint('Reel parse: parsing ${items.length} items for $username');
      final parsedItems = items
          .whereType<Map<String, dynamic>>()
          .map(StoryReelMedia.fromJson)
          .toList();

      if (parsedItems.isNotEmpty) {
        parsedReelMedia = parsedItems;
      }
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
        debugPrint('GraphQL parse: jsonData is null');
        return const InstagramStoriesResult(stories: [], totalCount: 0);
      }

      // Check for GraphQL errors first
      final graphqlErrors = jsonData['errors'] as List<dynamic>?;
      if (graphqlErrors != null && graphqlErrors.isNotEmpty) {
        debugPrint('GraphQL errors: $graphqlErrors');
      }

      final data = jsonData['data'] as Map<String, dynamic>?;
      if (data == null) {
        debugPrint('GraphQL parse: data is null, full response: $jsonData');
        return const InstagramStoriesResult(stories: [], totalCount: 0);
      }

      debugPrint('GraphQL data keys: ${data.keys}');

      // The GraphQL response wraps reels_media in an object: xdt_api__v1__feed__reels_media.reels_media
      final reelsMediaWrapper = data['xdt_api__v1__feed__reels_media'] as Map<String, dynamic>?;

      if (reelsMediaWrapper == null) {
        debugPrint('GraphQL parse: reelsMediaWrapper is null');
        return const InstagramStoriesResult(stories: [], totalCount: 0);
      }

      final reelsMedia = reelsMediaWrapper['reels_media'] as List<dynamic>?;

      if (reelsMedia == null) {
        debugPrint('GraphQL parse: reelsMedia is null');
        return const InstagramStoriesResult(stories: [], totalCount: 0);
      }

      debugPrint('GraphQL parse: found ${reelsMedia.length} reels');

      return _parseReelsList(reelsMedia);
    } catch (e) {
      debugPrint('Error parsing GraphQL stories response: $e');
      return const InstagramStoriesResult(stories: [], totalCount: 0);
    }
  }
}
