import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app_controller.dart';
import '../../core/widgets/app_message_card.dart';
import 'story_models.dart';

class StoriesScreen extends StatefulWidget {
  const StoriesScreen({super.key});

  @override
  State<StoriesScreen> createState() => _StoriesScreenState();
}

class _StoriesScreenState extends State<StoriesScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<InstagramStory> _followingStories = [];
  List<InstagramStory> _myStory = [];
  bool _isLoadingFollowing = false;
  bool _isLoadingMyStory = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadAllStories();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAllStories() async {
    await Future.wait([
      _loadFollowingStories(),
      _loadMyStory(),
    ]);
  }

  Future<void> _loadFollowingStories() async {
    final controller = context.read<AppController>();
    final session = controller.session;

    if (session == null) {
      setState(() {
        _errorMessage = 'No Instagram session. Please sign in first.';
        _isLoadingFollowing = false;
      });
      return;
    }

    setState(() {
      _isLoadingFollowing = true;
    });

    try {
      final result = await controller.fetchStories();
      setState(() {
        _followingStories = result.stories;
        _isLoadingFollowing = false;
      });
    } catch (error) {
      setState(() {
        _errorMessage = error.toString();
        _isLoadingFollowing = false;
      });
    }
  }

  Future<void> _loadMyStory() async {
    final controller = context.read<AppController>();
    final session = controller.session;

    if (session == null) {
      setState(() {
        _isLoadingMyStory = false;
      });
      return;
    }

    setState(() {
      _isLoadingMyStory = true;
    });

    try {
      final result = await controller.fetchUserStory();
      setState(() {
        _myStory = result.stories;
        _isLoadingMyStory = false;
      });
    } catch (error) {
      debugPrint('Error loading my story: $error');
      setState(() {
        _isLoadingMyStory = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final snapshot = controller.snapshot;

    return Column(
      children: [
        TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'My Story'),
            Tab(text: 'Following'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildMyStoryTab(snapshot != null),
              _buildFollowingTab(snapshot != null),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMyStoryTab(bool hasSnapshot) {
    if (_isLoadingMyStory) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Loading your story...'),
          ],
        ),
      );
    }

    if (_myStory.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          AppMessageCard(
            icon: Icons.auto_awesome_outlined,
            title: 'No story available',
            message: 'You haven\'t posted any story recently. Open Instagram to create one!',
          ),
        ],
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 0.7,
      ),
      itemCount: _myStory.length,
      itemBuilder: (context, index) {
        final story = _myStory[index];
        return _StoryTile(story: story, isOwnStory: true);
      },
    );
  }

  Widget _buildFollowingTab(bool hasSnapshot) {
    if (!hasSnapshot) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          AppMessageCard(
            icon: Icons.auto_awesome_outlined,
            title: 'No relationship data',
            message: 'Please sync your relationships first to see stories from accounts you follow.',
          ),
        ],
      );
    }

    if (_isLoadingFollowing) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Loading stories...'),
          ],
        ),
      );
    }

    if (_errorMessage != null && _followingStories.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppMessageCard(
            icon: Icons.error_outline,
            title: 'Unable to load stories',
            message: _errorMessage!,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _loadAllStories,
            icon: const Icon(Icons.refresh),
            label: const Text('Try Again'),
          ),
        ],
      );
    }

    if (_followingStories.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const AppMessageCard(
            icon: Icons.auto_awesome_outlined,
            title: 'No stories available',
            message: 'None of the accounts you follow have posted stories recently. Pull down to refresh.',
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _loadAllStories,
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh'),
          ),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: _loadAllStories,
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 0.7,
        ),
        itemCount: _followingStories.length,
        itemBuilder: (context, index) {
          final story = _followingStories[index];
          return _StoryTile(story: story, isOwnStory: false);
        },
      ),
    );
  }
}

class _StoryTile extends StatelessWidget {
  const _StoryTile({required this.story, required this.isOwnStory});

  final InstagramStory story;
  final bool isOwnStory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Story from ${story.username}'),
            duration: const Duration(seconds: 1),
          ),
        );
      },
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: story.hasStory
                  ? const LinearGradient(
                      colors: [
                        Colors.pink,
                        Colors.orange,
                        Colors.purple,
                        Colors.blue,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : null,
              border: story.hasStory
                  ? null
                  : Border.all(
                      color: theme.colorScheme.outline,
                      width: 1,
                    ),
            ),
            padding: story.hasStory ? const EdgeInsets.all(3) : EdgeInsets.zero,
            child: CircleAvatar(
              radius: 32,
              backgroundImage: story.profilePictureUrl != null
                  ? NetworkImage(story.profilePictureUrl!)
                  : null,
              child: story.profilePictureUrl == null
                  ? const Icon(Icons.person)
                  : null,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isOwnStory ? 'Your Story' : story.username,
            style: theme.textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
