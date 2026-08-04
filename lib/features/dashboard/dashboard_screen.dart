import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app_controller.dart';
import '../../core/errors/app_exception.dart' show AppErrorText;
import '../../core/utils/date_time_formatters.dart';
import '../../core/widgets/app_message_card.dart';
import '../../core/widgets/summary_stat_card.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _isLoadingProfile = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final controller = context.read<AppController>();
    // Skip if data is already loaded from loading screen
    if (controller.aboutThisAccountResult != null ||
        controller.userProfile != null ||
        controller.accountEditDataResult != null) {
      setState(() => _isLoadingProfile = false);
      return;
    }

    setState(() => _isLoadingProfile = true);
    try {
      // Try fetching user's own story first - it contains avatar and username
      try {
        await controller.fetchUserStory();
        debugPrint('User story loaded, profilePicUrl=${controller.userProfile?.profilePicUrl}, username=${controller.userProfile?.username}');
      } catch (e) {
        debugPrint('User story failed: $e');
      }

      // Try the account edit data endpoint (most reliable for username)
      try {
        await controller.fetchAccountEditData();
        debugPrint('AccountEditData success: username=${controller.accountEditDataResult?.username}');
      } catch (e) {
        debugPrint('AccountEditData failed, trying wbloks endpoint: $e');
        // Try wbloks endpoint for avatar/username
        try {
          await controller.fetchUserAboutThisAccount();
        } catch (e2) {
          debugPrint('AboutThisAccount failed, trying GraphQL profile: $e2');
          // Fall back to GraphQL profile endpoint
          try {
            await controller.fetchUserProfile();
          } catch (e3) {
            debugPrint('GraphQL profile failed, trying page extraction: $e3');
            // Last resort: try to extract profile picture from page DOM
            final pagePicUrl = await controller.extractProfilePictureFromPage();
            if (pagePicUrl != null && pagePicUrl.isNotEmpty) {
              debugPrint('Got profile picture from page DOM: $pagePicUrl');
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Failed to load profile: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingProfile = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final report = controller.relationshipReport;
    final historyReport = controller.relationshipHistoryReport;
    final aboutResult = controller.aboutThisAccountResult;
    final accountEditData = controller.accountEditDataResult;
    // Use data from accountEditData first (most reliable), then aboutThisAccount, then session data
    final username = accountEditData?.username ?? aboutResult?.username ?? controller.accountUsername;
    final profilePicUrl = aboutResult?.avatarUrl ?? controller.accountProfilePictureUrl;
    final fullName = accountEditData?.firstName ?? controller.accountFullName;
    final hasHistory = historyReport?.hasPreviousSnapshot == true;

    return RefreshIndicator(
      onRefresh: () async {
        await controller.reloadLocalState();
        await _loadProfile();
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      CircleAvatar(
                        radius: 40,
                        backgroundImage: profilePicUrl != null && profilePicUrl.isNotEmpty
                            ? NetworkImage(profilePicUrl)
                            : null,
                        child: profilePicUrl == null || profilePicUrl.isEmpty
                            ? Text(
                                (username ?? 'I').characters.first.toUpperCase(),
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 24),
                              )
                            : null,
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              username ?? 'Instagram account',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            if (fullName != null && fullName.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                fullName,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (_isLoadingProfile)
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Last sync: ${formatIsoDateTime(controller.snapshot?.createdAt)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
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
            label: Text(controller.isSyncing ? 'Syncing...' : 'Sync now'),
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
          if (report != null) ...<Widget>[
            GridView.count(
              crossAxisCount: 2,
              childAspectRatio: 1.15,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: <Widget>[
                SummaryStatCard(
                  label: 'Followers',
                  value: report.followers.length,
                  icon: Icons.people_alt_outlined,
                ),
                SummaryStatCard(
                  label: 'Following',
                  value: report.following.length,
                  icon: Icons.person_add_alt_1_outlined,
                ),
                SummaryStatCard(
                  label: 'Not following you back',
                  value: report.notFollowingBack.length,
                  icon: Icons.person_remove_alt_1_outlined,
                ),
                SummaryStatCard(
                  label: "You don't follow back",
                  value: report.fans.length,
                  icon: Icons.favorite_border,
                ),
                SummaryStatCard(
                  label: 'You follow each other',
                  value: report.mutual.length,
                  icon: Icons.people_outline,
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          AppMessageCard(
            icon: Icons.analytics_outlined,
            title: 'How these reports work',
            message:
                'Instagram lets the app read your current Followers and Following. The app calculates mutual and follow-back reports locally, compares your two latest local scans for change reports, and labels unsupported Instagram-only ideas honestly instead of guessing them.',
          ),
          const SizedBox(height: 16),
          if (report == null)
            const AppMessageCard(
              icon: Icons.cloud_download_outlined,
              title: 'No local snapshot yet',
              message:
                  'Tap "Sync now" to fetch followers and following, store the snapshot locally, and build your report catalog.',
            )
          else if (!hasHistory)
            AppMessageCard(
              icon: Icons.history_toggle_off,
              title: 'History-based reports need one more sync',
              message:
                  'Your latest scan was saved on ${formatIsoDateTime(historyReport?.latestSnapshotCreatedAt)}. Run one more sync later to unlock New followers, Lost followers, New following, and Lost following.',
            )
          else
            AppMessageCard(
              icon: Icons.compare_arrows,
              title: 'History comparison is active',
              message:
                  'The change reports below compare the latest scan from ${formatIsoDateTime(historyReport?.latestSnapshotCreatedAt)} against the previous scan from ${formatIsoDateTime(historyReport?.previousSnapshotCreatedAt)}.',
            ),
          const SizedBox(height: 24),
          Text(
            'Report catalog',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Show every report type with counts when the app can measure them, and clear explanations when it cannot.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Available from the latest sync',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          _ReportCategoryCard(
            title: 'Followers',
            countLabel: _countLabel(report?.followers.length),
            statusLabel: 'Latest sync',
            statusColor: Theme.of(context).colorScheme.primary,
            description:
                'Direct count from the Followers list returned by Instagram during your latest local sync.',
            detail: report == null
                ? 'Run "Sync now" to collect your first local snapshot.'
                : 'Updated from the latest scan on this device.',
          ),
          const SizedBox(height: 12),
          _ReportCategoryCard(
            title: 'Following',
            countLabel: _countLabel(report?.following.length),
            statusLabel: 'Latest sync',
            statusColor: Theme.of(context).colorScheme.primary,
            description:
                'Direct count from the Following list returned by Instagram during your latest local sync.',
            detail: report == null
                ? 'Run "Sync now" to collect your first local snapshot.'
                : 'Updated from the latest scan on this device.',
          ),
          const SizedBox(height: 24),
          Text(
            'Calculated from the latest local snapshot',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          _ReportCategoryCard(
            title: 'Not following you back',
            countLabel: _countLabel(report?.notFollowingBack.length),
            statusLabel: 'Calculated locally',
            statusColor: Theme.of(context).colorScheme.tertiary,
            description:
                'Accounts you follow that do not appear in your latest Followers snapshot. This is Following minus Followers.',
            detail: report == null
                ? 'A local snapshot is required before this can be calculated.'
                : 'Built by comparing your latest Followers and Following lists.',
          ),
          const SizedBox(height: 12),
          _ReportCategoryCard(
            title: "You don't follow back",
            countLabel: _countLabel(report?.fans.length),
            statusLabel: 'Calculated locally',
            statusColor: Theme.of(context).colorScheme.tertiary,
            description:
                'Accounts that follow you but do not appear in your latest Following snapshot. This is Followers minus Following.',
            detail: report == null
                ? 'A local snapshot is required before this can be calculated.'
                : 'Built by comparing your latest Followers and Following lists.',
          ),
          const SizedBox(height: 12),
          _ReportCategoryCard(
            title: 'You follow each other',
            countLabel: _countLabel(report?.mutual.length),
            statusLabel: 'Calculated locally',
            statusColor: Theme.of(context).colorScheme.tertiary,
            description:
                'Accounts that appear in both your latest Followers and Following snapshots.',
            detail: report == null
                ? 'A local snapshot is required before this can be calculated.'
                : 'Built from the intersection of your latest local lists.',
          ),
          const SizedBox(height: 24),
          Text(
            'Available after at least two scans',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          _ReportCategoryCard(
            title: 'New followers',
            countLabel: _historyCountLabel(
              hasHistory: hasHistory,
              count: historyReport?.newFollowers.length,
            ),
            statusLabel: hasHistory
                ? 'Compared across 2 scans'
                : 'Needs 2 scans',
            statusColor: Theme.of(context).colorScheme.secondary,
            description:
                'Accounts that appear in the latest Followers snapshot but were not in the previous saved scan on this device.',
            detail: hasHistory
                ? 'Compared from your two latest local snapshots.'
                : 'Instagram does not expose follow history. The app must save and compare scans over time.',
          ),
          const SizedBox(height: 12),
          _ReportCategoryCard(
            title: 'Lost followers',
            countLabel: _historyCountLabel(
              hasHistory: hasHistory,
              count: historyReport?.lostFollowers.length,
            ),
            statusLabel: hasHistory
                ? 'Compared across 2 scans'
                : 'Needs 2 scans',
            statusColor: Theme.of(context).colorScheme.secondary,
            description:
                'Accounts that were in the previous Followers snapshot but are missing from the latest saved scan on this device.',
            detail: hasHistory
                ? 'Compared from your two latest local snapshots.'
                : 'Instagram does not expose unfollow history. The app must save and compare scans over time.',
          ),
          const SizedBox(height: 12),
          _ReportCategoryCard(
            title: 'New following',
            countLabel: _historyCountLabel(
              hasHistory: hasHistory,
              count: historyReport?.newFollowing.length,
            ),
            statusLabel: hasHistory
                ? 'Compared across 2 scans'
                : 'Needs 2 scans',
            statusColor: Theme.of(context).colorScheme.secondary,
            description:
                'Accounts that appear in the latest Following snapshot but were not in the previous saved scan on this device.',
            detail: hasHistory
                ? 'Compared from your two latest local snapshots.'
                : 'The app needs one previous local scan before it can compare following changes.',
          ),
          const SizedBox(height: 12),
          _ReportCategoryCard(
            title: 'Lost following',
            countLabel: _historyCountLabel(
              hasHistory: hasHistory,
              count: historyReport?.lostFollowing.length,
            ),
            statusLabel: hasHistory
                ? 'Compared across 2 scans'
                : 'Needs 2 scans',
            statusColor: Theme.of(context).colorScheme.secondary,
            description:
                'Accounts that were in the previous Following snapshot but are missing from the latest saved scan on this device.',
            detail: hasHistory
                ? 'Compared from your two latest local snapshots.'
                : 'The app needs one previous local scan before it can compare following changes.',
          ),
          const SizedBox(height: 24),
          Text(
            'Not available from the current data source',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          _ReportCategoryCard(
            title: 'Blocked you / Unblocked you',
            statusLabel: 'Not available',
            statusColor: Theme.of(context).colorScheme.error,
            description:
                'Instagram does not provide a reliable report for who blocked or unblocked you through the data this app reads.',
            detail:
                'The app would only be guessing from indirect signals, so it stays honest and leaves this unsupported.',
          ),
          const SizedBox(height: 12),
          _ReportCategoryCard(
            title: 'Accounts deleted or disabled / Reactivated',
            statusLabel: 'Not available',
            statusColor: Theme.of(context).colorScheme.error,
            description:
                'The current sync only captures relationship lists, not durable account lifecycle states for deleted, disabled, or reactivated profiles.',
            detail:
                'Those states cannot be confirmed reliably from the data currently stored on this device.',
          ),
          const SizedBox(height: 12),
          _ReportCategoryCard(
            title: 'Ghost followers',
            statusLabel: 'Not available',
            statusColor: Theme.of(context).colorScheme.error,
            description:
                'Ghost followers need a custom engagement definition, such as likes, comments, or story views over time.',
            detail:
                'The app does not collect interaction activity, so it cannot score this honestly.',
          ),
          const SizedBox(height: 12),
          _ReportCategoryCard(
            title: 'Profile interactions / Story interactions',
            statusLabel: 'Not available',
            statusColor: Theme.of(context).colorScheme.error,
            description:
                'The current sync does not collect reliable profile-visit, story-view, like, or comment histories for long-term reporting.',
            detail:
                "Instagram does not expose a stable public report for these categories through this app's current flow.",
          ),
          const SizedBox(height: 12),
          _ReportCategoryCard(
            title:
                'Admirers / Admired / Profiles you are interested in / Top followers',
            statusLabel: 'Not available',
            statusColor: Theme.of(context).colorScheme.error,
            description:
                'These are product-specific ranking ideas rather than official Instagram report categories.',
            detail:
                'They would require private engagement signals or custom scoring that this app does not collect today.',
          ),
        ],
      ),
    );
  }
}

String _countLabel(int? count) {
  return count == null ? '—' : '$count';
}

String _historyCountLabel({required bool hasHistory, int? count}) {
  if (!hasHistory) {
    return '—';
  }

  return '$count';
}

class _ReportCategoryCard extends StatelessWidget {
  const _ReportCategoryCard({
    required this.title,
    required this.statusLabel,
    required this.statusColor,
    required this.description,
    this.countLabel,
    this.detail,
  });

  final String title;
  final String statusLabel;
  final Color statusColor;
  final String description;
  final String? countLabel;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (countLabel != null) ...<Widget>[
                  const SizedBox(width: 12),
                  Text(
                    countLabel!,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                statusLabel,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: statusColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(description),
            if (detail != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                detail!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
