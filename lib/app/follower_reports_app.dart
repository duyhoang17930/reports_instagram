import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/widgets/app_message_card.dart';
import '../features/auth/instagram_login_screen.dart';
import '../features/home/home_shell.dart';
import '../features/instagram/instagram_browser_transport.dart';
import '../features/settings/loading_screen.dart';
import 'app_controller.dart';
import 'app_theme.dart';

class FollowerReportsApp extends StatelessWidget {
  const FollowerReportsApp({super.key, required this.browserTransport});

  final InstagramBrowserTransport browserTransport;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Follower Reports',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: _AppRoot(browserTransport: browserTransport),
    );
  }
}

class _AppRoot extends StatelessWidget {
  const _AppRoot({required this.browserTransport});

  final InstagramBrowserTransport browserTransport;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();

    if (!controller.isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    Widget child;
    if (!controller.isSupportedPlatform) {
      child = Scaffold(
        appBar: AppBar(title: const Text('Follower Reports')),
        body: const SafeArea(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: AppMessageCard(
                icon: Icons.phone_iphone_outlined,
                title: 'Mobile only proof of concept',
                message:
                    'This app currently supports only Android and iOS because Instagram login and secure session storage run locally on the device.',
              ),
            ),
          ),
        ),
      );
    } else if (!controller.isSignedIn || controller.isAddingAccount) {
      child = const InstagramLoginScreen();
    } else if (controller.isLoadingData) {
      child = const LoadingScreen();
    } else {
      child = const HomeShell();
    }

    if (!controller.isSupportedPlatform) {
      return child;
    }

    return Stack(
      children: <Widget>[
        child,
        InstagramBrowserTransportHost(transport: browserTransport),
      ],
    );
  }
}
