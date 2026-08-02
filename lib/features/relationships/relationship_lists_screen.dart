import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app_controller.dart';
import '../../core/errors/app_exception.dart' show AppErrorText;
import '../../core/widgets/app_message_card.dart';
import '../../core/widgets/relationship_user_tile.dart';
import '../instagram/instagram_models.dart';

class RelationshipListsScreen extends StatefulWidget {
  const RelationshipListsScreen({super.key});

  @override
  State<RelationshipListsScreen> createState() =>
      _RelationshipListsScreenState();
}

class _RelationshipListsScreenState extends State<RelationshipListsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final report = controller.relationshipReport;
    final historyReport = controller.relationshipHistoryReport;

    if (report == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          if (controller.syncError != null) ...<Widget>[
            AppMessageCard(
              icon: Icons.error_outline,
              title: 'Unable to load lists',
              message: AppErrorText.describe(controller.syncError!),
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
          ],
          const AppMessageCard(
            icon: Icons.list_alt_outlined,
            title: 'No saved relationship snapshot',
            message:
                'Relationship tabs use the latest local snapshot. Run “Sync now” on the Dashboard first.',
          ),
        ],
      );
    }

    final tabs = <_RelationshipTabData>[
      _RelationshipTabData(
        label: 'Followers',
        users: _filterUsers(report.followers),
        emptyTitle: 'Nothing to show',
        emptyMessage:
            'No matching accounts were found in this local relationship list.',
      ),
      _RelationshipTabData(
        label: 'Following',
        users: _filterUsers(report.following),
        emptyTitle: 'Nothing to show',
        emptyMessage:
            'No matching accounts were found in this local relationship list.',
      ),
      _RelationshipTabData(
        label: 'Not following you back',
        users: _filterUsers(report.notFollowingBack),
        emptyTitle: 'Nothing to show',
        emptyMessage:
            'No matching accounts were found in this local relationship list.',
      ),
      _RelationshipTabData(
        label: 'You don’t follow back',
        users: _filterUsers(report.fans),
        emptyTitle: 'Nothing to show',
        emptyMessage:
            'No matching accounts were found in this local relationship list.',
      ),
      _RelationshipTabData(
        label: 'Mutual',
        users: _filterUsers(report.mutual),
        emptyTitle: 'Nothing to show',
        emptyMessage:
            'No matching accounts were found in this local relationship list.',
      ),
      _RelationshipTabData(
        label: 'New followers',
        users: historyReport?.hasPreviousSnapshot == true
            ? _filterUsers(historyReport!.newFollowers)
            : null,
        emptyTitle: historyReport?.hasPreviousSnapshot == true
            ? 'Nothing to show'
            : 'History not available yet',
        emptyMessage: historyReport?.hasPreviousSnapshot == true
            ? 'No matching accounts were found in this local relationship list.'
            : 'Run one more sync to compare follower changes between your two latest local snapshots.',
      ),
      _RelationshipTabData(
        label: 'Lost followers',
        users: historyReport?.hasPreviousSnapshot == true
            ? _filterUsers(historyReport!.lostFollowers)
            : null,
        emptyTitle: historyReport?.hasPreviousSnapshot == true
            ? 'Nothing to show'
            : 'History not available yet',
        emptyMessage: historyReport?.hasPreviousSnapshot == true
            ? 'No matching accounts were found in this local relationship list.'
            : 'Run one more sync to compare follower changes between your two latest local snapshots.',
      ),
      _RelationshipTabData(
        label: 'New following',
        users: historyReport?.hasPreviousSnapshot == true
            ? _filterUsers(historyReport!.newFollowing)
            : null,
        emptyTitle: historyReport?.hasPreviousSnapshot == true
            ? 'Nothing to show'
            : 'History not available yet',
        emptyMessage: historyReport?.hasPreviousSnapshot == true
            ? 'No matching accounts were found in this local relationship list.'
            : 'Run one more sync to compare following changes between your two latest local snapshots.',
      ),
      _RelationshipTabData(
        label: 'Lost following',
        users: historyReport?.hasPreviousSnapshot == true
            ? _filterUsers(historyReport!.lostFollowing)
            : null,
        emptyTitle: historyReport?.hasPreviousSnapshot == true
            ? 'Nothing to show'
            : 'History not available yet',
        emptyMessage: historyReport?.hasPreviousSnapshot == true
            ? 'No matching accounts were found in this local relationship list.'
            : 'Run one more sync to compare following changes between your two latest local snapshots.',
      ),
    ];

    return DefaultTabController(
      length: tabs.length,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Column(
              children: <Widget>[
                const AppMessageCard(
                  icon: Icons.info_outline,
                  title: 'How these lists work',
                  message:
                      'Followers, Following, Mutual, and the follow-back reports come from your latest local snapshot. New and lost reports compare your two latest local syncs on this device.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search by username or full name',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _query = '';
                              });
                            },
                            icon: const Icon(Icons.clear),
                          ),
                  ),
                  onChanged: (value) {
                    setState(() {
                      _query = value.trim().toLowerCase();
                    });
                  },
                ),
              ],
            ),
          ),
          TabBar(
            isScrollable: true,
            tabs: tabs
                .map((tab) => Tab(text: tab.label))
                .toList(growable: false),
          ),
          Expanded(
            child: TabBarView(
              children: tabs
                  .map(
                    (tab) => _RelationshipTabView(
                      users: tab.users,
                      emptyTitle: tab.emptyTitle,
                      emptyMessage: tab.emptyMessage,
                    ),
                  )
                  .toList(growable: false),
            ),
          ),
        ],
      ),
    );
  }

  List<InstagramRelationshipUser> _filterUsers(
    List<InstagramRelationshipUser> users,
  ) {
    if (_query.isEmpty) {
      return users;
    }

    return users
        .where((user) {
          final username = user.username.toLowerCase();
          final fullName = user.fullName?.toLowerCase() ?? '';
          return username.contains(_query) || fullName.contains(_query);
        })
        .toList(growable: false);
  }
}

class _RelationshipTabData {
  const _RelationshipTabData({
    required this.label,
    required this.users,
    required this.emptyTitle,
    required this.emptyMessage,
  });

  final String label;
  final List<InstagramRelationshipUser>? users;
  final String emptyTitle;
  final String emptyMessage;
}

class _RelationshipTabView extends StatelessWidget {
  const _RelationshipTabView({
    required this.users,
    required this.emptyTitle,
    required this.emptyMessage,
  });

  final List<InstagramRelationshipUser>? users;
  final String emptyTitle;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    if (users == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AppMessageCard(
            icon: Icons.history_toggle_off,
            title: emptyTitle,
            message: emptyMessage,
          ),
        ),
      );
    }

    if (users!.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AppMessageCard(
            icon: Icons.inbox_outlined,
            title: emptyTitle,
            message: emptyMessage,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(top: 12, bottom: 24),
      itemCount: users!.length,
      itemBuilder: (context, index) =>
          RelationshipUserTile(user: users![index]),
      separatorBuilder: (context, index) => const Divider(height: 1),
    );
  }
}
