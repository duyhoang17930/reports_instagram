import 'package:flutter/foundation.dart';

class PlatformSupport {
  static bool get isMobile {
    if (kIsWeb) {
      return false;
    }

    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }
}
