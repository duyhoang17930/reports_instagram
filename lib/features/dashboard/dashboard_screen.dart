import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app_controller.dart';
import '../../core/errors/app_exception.dart' show AppErrorText;
import '../../core/utils/date_time_formatters.dart';
import '../../core/widgets/app_message_card.dart';
import '../../core/widgets/summary_stat_card.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final report = controller.relationshipReport;
    final username = controller.accountUsername;

    return RefreshIndicator(
      onRefresh: controller.reloadLocalState,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: <Widget>[
                  CircleAvatar(
                    radius: 28,
                    backgroundImage: controller.accountProfilePictureUrl != null &&
                            controller.accountProfilePictureUrl!.isNotEmpty
                        ? NetworkImage(controller.accountProfilePictureUrl!)
                        : null,
                    child: controller.accountProfilePictureUrl == null ||
                            controller.accountProfilePictureUrl!.isEmpty
                        ? Text(
                            (username ?? 'I').characters.first.toUpperCase(),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          )
                        : null,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          username ?? 'Instagram account',
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Last sync: ${formatIsoDateTime(controller.snapshot?.createdAt)}',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: controller.isSyncing ? null : controller.syncNow,
            icon: controller.isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
            label: Text(
              controller.isSyncing ? 'Syncing...' : 'Sync now',
            ),
          ),
          const SizedBox(height: 16),
          if (controller.syncProgressMessage != null) ...<Widget>[
            AppMessageCard(
              icon: Icons.sync_outlined,
              title: 'Sync progress',
              message: controller.syncProgressMessage!,
            ),
            const SizedBox(height: 16),
          ],
          if (controller.showSessionExpiredWarning) ...<Widget>[
            AppMessageCard(
              icon: Icons.warning_amber_rounded,
              title: 'Session expired',
              message:
                  'Your saved Instagram session expired. Sign in again before syncing.',
              color: Theme.of(context).colorScheme.error,
              action: FilledButton.tonal(
                onPressed: controller.deleteLocalSession,
                child: const Text('Sign in again'),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (controller.syncError != null) ...<Widget>[
            AppMessageCard(
              icon: Icons.error_outline,
              title: 'Sync failed',
              message: AppErrorText.describe(controller.syncError!),
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
          ],
          GridView.count(
            crossAxisCount: 2,
            childAspectRatio: 1.25,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: <Widget>[
              SummaryStatCard(
                label: 'Followers',
                value: report?.followers.length ?? 0,
                icon: Icons.people_alt_outlined,
              ),
              SummaryStatCard(
                label: 'Following',
                value: report?.following.length ?? 0,
                icon: Icons.person_add_alt_1_outlined,
              ),
              SummaryStatCard(
                label: 'Not following back',
                value: report?.notFollowingBack.length ?? 0,
                icon: Icons.person_remove_alt_1_outlined,
              ),
              SummaryStatCard(
                label: 'Fans',
                value: report?.fans.length ?? 0,
                icon: Icons.favorite_border,
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (report == null)
            const AppMessageCard(
              icon: Icons.cloud_download_outlined,
              title: 'No local snapshot yet',
              message:
                  'Tap “Sync now” to fetch followers and following, store the snapshot locally, and build your report.',
            )
          else
            AppMessageCard(
              icon: Icons.people_outline,
              title: 'Mutual accounts',
              message:
                  '${report.mutual.length} accounts follow each other between the local Followers and Following snapshots.',
            ),
        ],
      ),
    );
  }
}
