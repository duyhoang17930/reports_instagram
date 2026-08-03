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

class _StoriesScreenState extends State<StoriesScreen> {
  List<InstagramStory> _stories = [];
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadStories();
  }

  Future<void> _loadStories() async {
    final controller = context.read<AppController>();
    final session = controller.session;

    if (session == null) {
      setState(() {
        _errorMessage = 'No Instagram session. Please sign in first.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await controller.fetchStories();
      setState(() {
        _stories = result.stories;
        _isLoading = false;
      });
    } catch (error) {
      setState(() {
        _errorMessage = error.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();
    final snapshot = controller.snapshot;

    if (_isLoading) {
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

    if (_errorMessage != null) {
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
            onPressed: _loadStories,
            icon: const Icon(Icons.refresh),
            label: const Text('Try Again'),
          ),
        ],
      );
    }

    if (snapshot == null) {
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

    if (_stories.isEmpty) {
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
            onPressed: _loadStories,
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh'),
          ),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: _loadStories,
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 0.7,
        ),
        itemCount: _stories.length,
        itemBuilder: (context, index) {
          final story = _stories[index];
          return _StoryTile(story: story);
        },
      ),
    );
  }
}

class _StoryTile extends StatelessWidget {
  const _StoryTile({required this.story});

  final InstagramStory story;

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
            story.username,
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
