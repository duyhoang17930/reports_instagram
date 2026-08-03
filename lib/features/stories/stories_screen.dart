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
  InstagramStory? _selectedFollowingStory;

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
    // Load sequentially to avoid browser transport race condition
    await _loadMyStory();
    await _loadFollowingStories();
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
      debugPrint('Following stories loaded: ${result.stories.length} stories');
      for (final story in result.stories) {
        debugPrint('  - ${story.username}: hasStory=${story.hasStory}, media=${story.latestStoryReelMedia?.length} items');
      }
      setState(() {
        _followingStories = result.stories;
        _isLoadingFollowing = false;
      });
    } catch (error) {
      debugPrint('Following stories error: $error');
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

    // Show the first story directly (your own story)
    final myStory = _myStory.first;
    final storyMedia = myStory.latestStoryReelMedia;

    if (storyMedia == null || storyMedia.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          AppMessageCard(
            icon: Icons.image_not_supported_outlined,
            title: 'Cannot load story',
            message: 'Story media is not available.',
          ),
        ],
      );
    }

    // Display the story media directly
    final media = storyMedia.first;

    return SingleChildScrollView(
      child: Column(
        children: [
          // Story header
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundImage: myStory.profilePictureUrl != null
                      ? NetworkImage(myStory.profilePictureUrl!)
                      : null,
                  child: myStory.profilePictureUrl == null
                      ? const Icon(Icons.person)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        myStory.username,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      Text(
                        'Your Story',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    // Optionally close or go back
                  },
                ),
              ],
            ),
          ),

          // Story media - image or video placeholder
          if (media.isVideo)
            Container(
              width: double.infinity,
              height: 400,
              color: Colors.black,
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.videocam, size: 64, color: Colors.white54),
                    SizedBox(height: 8),
                    Text(
                      'Video story',
                      style: TextStyle(color: Colors.white54),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Video playback not yet implemented',
                      style: TextStyle(color: Colors.white38, fontSize: 12),
                    ),
                  ],
                ),
              ),
            )
          else
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxHeight: 600),
              child: AspectRatio(
                aspectRatio: 9 / 16,
                child: Image.network(
                  media.mediaUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Container(
                      color: Colors.black,
                      child: Center(
                        child: CircularProgressIndicator(
                          value: loadingProgress.expectedTotalBytes != null
                              ? loadingProgress.cumulativeBytesLoaded /
                                  loadingProgress.expectedTotalBytes!
                              : null,
                          color: Colors.white,
                        ),
                      ),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      color: Colors.grey[900],
                      child: const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.broken_image, size: 64, color: Colors.white54),
                            SizedBox(height: 8),
                            Text(
                              'Failed to load image',
                              style: TextStyle(color: Colors.white54),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFollowingStoryView(InstagramStory story) {
    final storyMedia = story.latestStoryReelMedia;

    if (storyMedia == null || storyMedia.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const AppMessageCard(
            icon: Icons.image_not_supported_outlined,
            title: 'Cannot load story',
            message: 'Story media is not available.',
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () {
              setState(() {
                _selectedFollowingStory = null;
              });
            },
            icon: const Icon(Icons.arrow_back),
            label: const Text('Back'),
          ),
        ],
      );
    }

    final media = storyMedia.first;

    return SingleChildScrollView(
      child: Column(
        children: [
          // Story header with back button
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () {
                    setState(() {
                      _selectedFollowingStory = null;
                    });
                  },
                ),
                const SizedBox(width: 8),
                CircleAvatar(
                  radius: 24,
                  backgroundImage: story.profilePictureUrl != null
                      ? NetworkImage(story.profilePictureUrl!)
                      : null,
                  child: story.profilePictureUrl == null
                      ? const Icon(Icons.person)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        story.username,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      Text(
                        'Following',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Story media - image or video placeholder
          if (media.isVideo)
            Container(
              width: double.infinity,
              height: 400,
              color: Colors.black,
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.videocam, size: 64, color: Colors.white54),
                    SizedBox(height: 8),
                    Text(
                      'Video story',
                      style: TextStyle(color: Colors.white54),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Video playback not yet implemented',
                      style: TextStyle(color: Colors.white38, fontSize: 12),
                    ),
                  ],
                ),
              ),
            )
          else
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxHeight: 600),
              child: AspectRatio(
                aspectRatio: 9 / 16,
                child: Image.network(
                  media.mediaUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Container(
                      color: Colors.black,
                      child: Center(
                        child: CircularProgressIndicator(
                          value: loadingProgress.expectedTotalBytes != null
                              ? loadingProgress.cumulativeBytesLoaded /
                                  loadingProgress.expectedTotalBytes!
                              : null,
                          color: Colors.white,
                        ),
                      ),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      color: Colors.grey[900],
                      child: const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.broken_image, size: 64, color: Colors.white54),
                            SizedBox(height: 8),
                            Text(
                              'Failed to load image',
                              style: TextStyle(color: Colors.white54),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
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

    // If a story is selected, show it directly
    if (_selectedFollowingStory != null) {
      return _buildFollowingStoryView(_selectedFollowingStory!);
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
          return _StoryTile(
            story: story,
            isOwnStory: false,
            onTap: () {
              setState(() {
                _selectedFollowingStory = story;
              });
            },
          );
        },
      ),
    );
  }
}

class _StoryTile extends StatelessWidget {
  const _StoryTile({
    required this.story,
    required this.isOwnStory,
    this.onTap,
  });

  final InstagramStory story;
  final bool isOwnStory;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: onTap ?? () {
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
