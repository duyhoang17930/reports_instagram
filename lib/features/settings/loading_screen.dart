import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app_controller.dart';

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  @override
  void initState() {
    super.initState();
    // Start loading data when screen appears
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppController>().loadAllData();
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AppController>();

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const CircularProgressIndicator(),
                const SizedBox(height: 24),
                Text(
                  'Loading your data...',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                Text(
                  controller.loadingDataMessage ?? 'Please wait',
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
                  controller.loadingDataMessage == 'Loading your story...',
                ),
                _buildProgressStep(
                  context,
                  'Following stories',
                  controller.loadingDataMessage == 'Loading following stories...',
                ),
                _buildProgressStep(
                  context,
                  'Followers data',
                  controller.loadingDataMessage == 'Loading followers data...',
                ),
                _buildProgressStep(
                  context,
                  'Profile data',
                  controller.loadingDataMessage == 'Loading profile data...',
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
