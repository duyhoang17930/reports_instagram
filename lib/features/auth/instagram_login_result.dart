import '../../core/errors/app_exception.dart';
import '../instagram/instagram_models.dart';

enum InstagramLoginResultStatus {
  success,
  canceled,
  challengeRequired,
  checkpointRequired,
  consentRequired,
  twoFactorIncomplete,
  error,
}

class InstagramLoginResult {
  const InstagramLoginResult({
    required this.status,
    this.session,
    this.error,
  });

  factory InstagramLoginResult.success(InstagramSession session) {
    return InstagramLoginResult(
      status: InstagramLoginResultStatus.success,
      session: session,
    );
  }

  factory InstagramLoginResult.canceled() {
    return const InstagramLoginResult(
      status: InstagramLoginResultStatus.canceled,
      error: AppException(
        AppExceptionType.userCanceledLogin,
        'The user dismissed the Instagram login flow.',
      ),
    );
  }

  factory InstagramLoginResult.challengeRequired() {
    return const InstagramLoginResult(
      status: InstagramLoginResultStatus.challengeRequired,
      error: AppException(
        AppExceptionType.challengeRequired,
        'Instagram presented a challenge page.',
      ),
    );
  }

  factory InstagramLoginResult.checkpointRequired() {
    return const InstagramLoginResult(
      status: InstagramLoginResultStatus.checkpointRequired,
      error: AppException(
        AppExceptionType.checkpointRequired,
        'Instagram presented a checkpoint page.',
      ),
    );
  }

  factory InstagramLoginResult.consentRequired() {
    return const InstagramLoginResult(
      status: InstagramLoginResultStatus.consentRequired,
      error: AppException(
        AppExceptionType.consentRequired,
        'Instagram presented a consent page.',
      ),
    );
  }

  factory InstagramLoginResult.twoFactorIncomplete() {
    return const InstagramLoginResult(
      status: InstagramLoginResultStatus.twoFactorIncomplete,
      error: AppException(
        AppExceptionType.twoFactorIncomplete,
        'Two-factor authentication was not completed.',
      ),
    );
  }

  factory InstagramLoginResult.error(AppException error) {
    return InstagramLoginResult(
      status: InstagramLoginResultStatus.error,
      error: error,
    );
  }

  final InstagramLoginResultStatus status;
  final InstagramSession? session;
  final AppException? error;
}
