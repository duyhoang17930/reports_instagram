import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app_controller.dart';

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  bool _hasStartedLoading = false;

  @override
  void initState() {
    super.initState();
    // Start loading data when screen appears
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startLoading();
    });
  }

  void _startLoading() {
    if (!_hasStartedLoading) {
      _hasStartedLoading = true;
      context.read<AppController>().loadAllData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();

    // If loading is complete, show done state briefly then let parent handle navigation
    if (!_hasStartedLoading) {
      return const SizedBox.shrink();
    }

    final isLoading = controller.isLoadingData;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (isLoading)
                  const CircularProgressIndicator()
                else
                  const Icon(
                    Icons.check_circle,
                    size: 64,
                    color: Colors.green,
                  ),
                const SizedBox(height: 24),
                Text(
                  isLoading ? 'Loading your data...' : 'Loading complete!',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                Text(
                  controller.loadingDataMessage ?? (isLoading ? 'Please wait' : 'All data loaded'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                // Progress steps
                _buildProgressStep(
                  context,
                  'Your story',
                  controller.loadingDataMessage == 'Loading your story...' || (!isLoading && controller.userProfile != null),
                ),
                _buildProgressStep(
                  context,
                  'Following stories',
                  controller.loadingDataMessage == 'Loading following stories...',
                ),
                _buildProgressStep(
                  context,
                  'Followers data',
                  controller.loadingDataMessage == 'Loading followers data...' || (!isLoading && controller.snapshot != null),
                ),
                _buildProgressStep(
                  context,
                  'Profile data',
                  controller.loadingDataMessage == 'Loading profile data...' || (!isLoading && controller.aboutThisAccountResult != null),
                ),
                const SizedBox(height: 32),
                if (!isLoading)
                  Text(
                    'Welcome back!',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgressStep(BuildContext context, String label, bool isActive) {
    final color = isActive
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.outline;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(
            isActive ? Icons.check_circle : Icons.circle_outlined,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}
