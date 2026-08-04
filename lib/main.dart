import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'app/app_controller.dart';
import 'app/follower_reports_app.dart';
import 'core/storage/instagram_session_storage.dart';
import 'core/storage/instagram_snapshot_storage.dart';
import 'core/storage/instagram_profile_storage.dart';
import 'core/storage/app_settings_storage.dart';
import 'features/instagram/instagram_browser_transport.dart';
import 'features/instagram/instagram_client.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final sessionStorage = InstagramSessionStorage();
  final snapshotStorage = InstagramSnapshotStorage();
  final profileStorage = InstagramProfileStorage();
  final settingsStorage = AppSettingsStorage();
  final browserTransport = InstagramBrowserTransport();
  final instagramClient = InstagramClient(sessionStorage: sessionStorage);
  final appController = AppController(
    sessionStorage: sessionStorage,
    snapshotStorage: snapshotStorage,
    profileStorage: profileStorage,
    instagramClient: instagramClient,
    browserTransport: browserTransport,
    settingsStorage: settingsStorage,
  )..initialize();

  runApp(
    ChangeNotifierProvider<AppController>.value(
      value: appController,
      child: FollowerReportsApp(browserTransport: browserTransport),
    ),
  );
}
