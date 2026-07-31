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
  State<RelationshipListsScreen> createState() => _RelationshipListsScreenState();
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

    return DefaultTabController(
      length: 5,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: TextField(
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
          ),
          const TabBar(
            isScrollable: true,
            tabs: <Widget>[
              Tab(text: 'Followers'),
              Tab(text: 'Following'),
              Tab(text: 'Not following back'),
              Tab(text: 'Fans'),
              Tab(text: 'Mutual'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                _RelationshipTabView(users: _filterUsers(report.followers)),
                _RelationshipTabView(users: _filterUsers(report.following)),
                _RelationshipTabView(users: _filterUsers(report.notFollowingBack)),
                _RelationshipTabView(users: _filterUsers(report.fans)),
                _RelationshipTabView(users: _filterUsers(report.mutual)),
              ],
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

    return users.where((user) {
      final username = user.username.toLowerCase();
      final fullName = user.fullName?.toLowerCase() ?? '';
      return username.contains(_query) || fullName.contains(_query);
    }).toList(growable: false);
  }
}

class _RelationshipTabView extends StatelessWidget {
  const _RelationshipTabView({
    required this.users,
  });

  final List<InstagramRelationshipUser> users;

  @override
  Widget build(BuildContext context) {
    if (users.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: AppMessageCard(
            icon: Icons.inbox_outlined,
            title: 'Nothing to show',
            message: 'No matching accounts were found in this local relationship list.',
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.only(top: 12, bottom: 24),
      itemCount: users.length,
      itemBuilder: (context, index) => RelationshipUserTile(user: users[index]),
      separatorBuilder: (context, index) => const Divider(height: 1),
    );
  }
}
