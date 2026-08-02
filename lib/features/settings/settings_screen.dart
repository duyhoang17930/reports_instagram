import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app_controller.dart';
import '../../core/utils/date_time_formatters.dart';
import '../../core/widgets/app_message_card.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Connected account',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Text(controller.accountUsername ?? 'Not available'),
                const SizedBox(height: 8),
                Text('Session status: ${controller.sessionStatusLabel}'),
                const SizedBox(height: 8),
                Text(
                  'Last sync: ${formatIsoDateTime(controller.snapshot?.createdAt)}',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const AppMessageCard(
          icon: Icons.lock_outline,
          title: 'Local-only storage',
          message:
              'Sensitive Instagram session values stay in secure device storage. Followers, following, and the two latest report snapshots are stored only on this device so the app can compare scans over time.',
        ),
        const SizedBox(height: 16),
        FilledButton.tonalIcon(
          onPressed: controller.clearCachedFollowerData,
          icon: const Icon(Icons.delete_sweep_outlined),
          label: const Text('Clear cached follower data'),
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: controller.deleteLocalSession,
          icon: const Icon(Icons.logout),
          label: const Text('Delete local session'),
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: controller.disconnectInstagram,
          icon: const Icon(Icons.link_off_outlined),
          label: const Text('Disconnect Instagram'),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: controller.deleteAllLocalData,
          icon: const Icon(Icons.delete_forever_outlined),
          label: const Text('Delete all local app data'),
        ),
      ],
    );
  }
}
