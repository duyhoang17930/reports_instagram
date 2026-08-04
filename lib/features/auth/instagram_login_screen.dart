import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app_controller.dart';
import '../../core/errors/app_exception.dart';
import '../../core/widgets/app_message_card.dart';
import 'instagram_login_result.dart';
import 'instagram_login_webview.dart';

class InstagramLoginScreen extends StatelessWidget {
  const InstagramLoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final authError = controller.authError;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Spacer(),
              CircleAvatar(
                radius: 42,
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                child: Icon(
                  Icons.bar_chart_rounded,
                  size: 42,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Follower Reports',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Compare Instagram followers and following locally on your phone.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'You sign in on Instagram\'s own page inside the app. Credentials are not entered into a custom form.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 32),
              if (controller.isAuthenticating)
                const Padding(
                  padding: EdgeInsets.only(bottom: 20),
                  child: LinearProgressIndicator(),
                ),
              if (authError != null) ...<Widget>[
                AppMessageCard(
                  icon: _iconForError(authError),
                  title: _titleForError(authError),
                  message: AppErrorText.describe(authError),
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(height: 20),
              ],
              FilledButton(
                onPressed: controller.isAuthenticating
                    ? null
                    : () => _startInstagramLogin(context),
                child: Text(
                  controller.isAuthenticating
                      ? 'Saving session...'
                      : 'Continue with Instagram',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'This proof of concept stores Instagram cookies only on this device and keeps follower reports local.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startInstagramLogin(BuildContext context) async {
    final controller = context.read<AppController>();
    controller.clearAuthError();

    final result = await Navigator.of(context).push<InstagramLoginResult>(
      MaterialPageRoute<InstagramLoginResult>(
        builder: (_) => const InstagramLoginWebViewPage(),
      ),
    );

    if (!context.mounted || result == null) {
      return;
    }

    switch (result.status) {
      case InstagramLoginResultStatus.success:
        try {
          if (controller.isAddingAccount) {
            await controller.finishAddingAccount(result.session!);
          } else {
            await controller.completeLogin(result.session!);
          }
        } catch (error) {
          if (error is AppException) {
            controller.registerLoginIssue(error);
          } else {
            controller.registerLoginIssue(
              AppException(AppExceptionType.unknown, error.toString()),
            );
          }
        }
        break;
      case InstagramLoginResultStatus.canceled:
        // If canceled during add account, restore previous session
        if (controller.isAddingAccount) {
          await controller.cancelAddingAccount();
        }
        controller.registerLoginIssue(
          const AppException(
            AppExceptionType.userCanceledLogin,
            'Login was canceled.',
          ),
        );
        break;
      case InstagramLoginResultStatus.challengeRequired:
      case InstagramLoginResultStatus.checkpointRequired:
      case InstagramLoginResultStatus.consentRequired:
      case InstagramLoginResultStatus.twoFactorIncomplete:
      case InstagramLoginResultStatus.error:
        // If failed during add account, restore previous session
        if (controller.isAddingAccount) {
          await controller.cancelAddingAccount();
        }
        controller.registerLoginIssue(
          result.error ??
              const AppException(
                AppExceptionType.unknown,
                'Instagram login failed for an unknown reason.',
              ),
        );
        break;
    }
  }

  static IconData _iconForError(AppException error) {
    switch (error.type) {
      case AppExceptionType.challengeRequired:
      case AppExceptionType.checkpointRequired:
        return Icons.security_outlined;
      case AppExceptionType.consentRequired:
        return Icons.fact_check_outlined;
      case AppExceptionType.twoFactorIncomplete:
        return Icons.phonelink_lock_outlined;
      case AppExceptionType.userCanceledLogin:
        return Icons.cancel_outlined;
      case AppExceptionType.badRequest:
        return Icons.http_outlined;
      default:
        return Icons.error_outline;
    }
  }

  static String _titleForError(AppException error) {
    switch (error.type) {
      case AppExceptionType.challengeRequired:
        return 'Challenge required';
      case AppExceptionType.checkpointRequired:
        return 'Checkpoint required';
      case AppExceptionType.consentRequired:
        return 'Consent required';
      case AppExceptionType.twoFactorIncomplete:
        return 'Two-factor incomplete';
      case AppExceptionType.userCanceledLogin:
        return 'Login canceled';
      case AppExceptionType.badRequest:
        return 'Instagram returned HTTP 400';
      default:
        return 'Authentication error';
    }
  }
}
