enum AppExceptionType {
  missingSession,
  sessionExpired,
  userCanceledLogin,
  twoFactorIncomplete,
  challengeRequired,
  checkpointRequired,
  consentRequired,
  badRequest,
  unauthorized,
  forbidden,
  rateLimited,
  unexpectedHtml,
  malformedJson,
  schemaChanged,
  networkTimeout,
  partialPaginationFailure,
  webViewCookieUnavailable,
  secureStorageFailure,
  storageFailure,
  unsupportedPlatform,
  unknown,
}

class AppException implements Exception {
  const AppException(
    this.type,
    this.message, {
    this.cause,
    this.stackTrace,
  });

  final AppExceptionType type;
  final String message;
  final Object? cause;
  final StackTrace? stackTrace;

  @override
  String toString() => 'AppException(type: $type, message: $message)';
}

class AppErrorText {
  static String describe(Object error) {
    if (error is! AppException) {
      return 'Something went wrong. Please try again.';
    }

    switch (error.type) {
      case AppExceptionType.missingSession:
        return 'Your Instagram session is missing. Please sign in again.';
      case AppExceptionType.sessionExpired:
      case AppExceptionType.unauthorized:
      case AppExceptionType.forbidden:
        return 'Your Instagram session has expired. Please sign in again.';
      case AppExceptionType.userCanceledLogin:
        return 'Instagram sign-in was canceled.';
      case AppExceptionType.twoFactorIncomplete:
        return 'Two-factor authentication was not completed.';
      case AppExceptionType.challengeRequired:
        return 'Instagram requires a challenge before this account can continue.';
      case AppExceptionType.checkpointRequired:
        return 'Instagram requires a checkpoint review before this account can continue.';
      case AppExceptionType.consentRequired:
        return 'Instagram requires additional consent before this account can continue.';
      case AppExceptionType.badRequest:
        return error.message;
      case AppExceptionType.rateLimited:
        return 'Instagram rate-limited this session. Please wait before syncing again.';
      case AppExceptionType.unexpectedHtml:
        return 'Instagram returned an unexpected HTML page instead of JSON.';
      case AppExceptionType.malformedJson:
        return 'Instagram returned malformed JSON.';
      case AppExceptionType.schemaChanged:
        return 'Instagram changed its response format. The app could not read the response.';
      case AppExceptionType.networkTimeout:
        return 'The request timed out. Check your network connection and try again.';
      case AppExceptionType.partialPaginationFailure:
        return 'Sync stopped before all pages were fetched. Your previous saved snapshot was kept.';
      case AppExceptionType.webViewCookieUnavailable:
        return 'The app could not read Instagram cookies from the embedded browser.';
      case AppExceptionType.secureStorageFailure:
        return 'The app could not read or write secure Instagram session data.';
      case AppExceptionType.storageFailure:
        return 'The app could not read or write local snapshot data.';
      case AppExceptionType.unsupportedPlatform:
        return 'This proof of concept currently supports only Android and iOS.';
      case AppExceptionType.unknown:
        return error.message;
    }
  }
}
