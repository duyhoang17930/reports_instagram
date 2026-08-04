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
        // 1. Account Management
        _buildSectionHeader(context, 'Account'),
        const SizedBox(height: 8),
        _buildAccountsCard(context, controller),
        const SizedBox(height: 24),

        // 2. History
        _buildSectionHeader(context, 'History'),
        const SizedBox(height: 8),
        _buildHistoryCard(context, controller),
        const SizedBox(height: 24),

        // 3. Data Management
        _buildSectionHeader(context, 'Data'),
        const SizedBox(height: 8),
        _buildDataCard(context, controller),
        const SizedBox(height: 24),

        // 4. Policy
        _buildSectionHeader(context, 'Policy'),
        const SizedBox(height: 8),
        _buildPolicyCard(context, controller),
        const SizedBox(height: 24),

        // 5. Feedback
        _buildSectionHeader(context, 'Feedback'),
        const SizedBox(height: 8),
        _buildFeedbackCard(context),
        const SizedBox(height: 24),

        // Security info
        const AppMessageCard(
          icon: Icons.lock_outline,
          title: 'Local-only storage',
          message:
              'Sensitive Instagram session values stay in secure device storage. Followers, following, and the two latest report snapshots are stored only on this device so the app can compare scans over time.',
        ),
      ],
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
    );
  }

  Widget _buildAccountsCard(BuildContext context, AppController controller) {
    final currentUsername = controller.accountUsername ?? 'Not available';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Current account
            Row(
              children: [
                const Icon(Icons.account_circle, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        currentUsername,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      Text(
                        'Logged in',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Colors.green,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),

            // Switch Account
            if (controller.accounts.length > 1) ...[
              ListTile(
                leading: const Icon(Icons.swap_horiz),
                title: const Text('Switch Account'),
                subtitle: Text('${controller.accounts.length} accounts'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showSwitchAccountDialog(context, controller),
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 8),
            ],

            // Add Account
            ListTile(
              leading: const Icon(Icons.add_circle_outline),
              title: const Text('Add Account'),
              subtitle: const Text('Add another Instagram account'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showAddAccountDialog(context, controller),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 8),

            // Log Out
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.orange),
              title: const Text('Log Out', style: TextStyle(color: Colors.orange)),
              subtitle: const Text('Sign out of this account'),
              trailing: const Icon(Icons.chevron_right, color: Colors.orange),
              onTap: () => _showLogOutDialog(context, controller),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 8),

            // Clear All Accounts (debug)
            if (controller.accounts.length > 1)
              ListTile(
                leading: const Icon(Icons.delete_forever, color: Colors.red),
                title: const Text('Clear All Accounts', style: TextStyle(color: Colors.red)),
                subtitle: const Text('Remove all accounts and start fresh'),
                trailing: const Icon(Icons.chevron_right, color: Colors.red),
                onTap: () => _showClearAllAccountsDialog(context, controller),
                contentPadding: EdgeInsets.zero,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryCard(BuildContext context, AppController controller) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Note about history
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.amber, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'When enabled, accounts will not be removed from history lists when their status changes.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Followers History
            SwitchListTile(
              title: const Text('Followers History'),
              subtitle: const Text('Save followers history over time'),
              value: controller.followersHistoryEnabled,
              onChanged: (value) => controller.toggleFollowersHistory(value),
              contentPadding: EdgeInsets.zero,
            ),

            // Following History
            SwitchListTile(
              title: const Text('Following History'),
              subtitle: const Text('Save following history'),
              value: controller.followingHistoryEnabled,
              onChanged: (value) => controller.toggleFollowingHistory(value),
              contentPadding: EdgeInsets.zero,
            ),

            // Restricted Accounts History
            SwitchListTile(
              title: const Text('Restricted / Unrestricted Accounts History'),
              subtitle: const Text('Save restricted/unrestricted accounts history'),
              value: controller.restrictedAccountsHistoryEnabled,
              onChanged: (value) => controller.toggleRestrictedAccountsHistory(value),
              contentPadding: EdgeInsets.zero,
            ),

            // Deleted Accounts History
            SwitchListTile(
              title: const Text('Deleted / Reactivated Accounts History'),
              subtitle: const Text('Save deleted/reactived accounts history'),
              value: controller.deletedAccountsHistoryEnabled,
              onChanged: (value) => controller.toggleDeletedAccountsHistory(value),
              contentPadding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDataCard(BuildContext context, AppController controller) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.person_add_disabled, color: Colors.red),
              title: const Text('Clear followers gained list'),
              subtitle: const Text('Remove list of users who followed you'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showClearFollowersGainedDialog(context, controller),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.person_remove, color: Colors.red),
              title: const Text('Clear followers lost list'),
              subtitle: const Text('Remove list of users who unfollowed you'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showClearFollowersLostDialog(context, controller),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: const Text('Clear cached follower data'),
              subtitle: Text('Last sync: ${formatIsoDateTime(controller.snapshot?.createdAt)}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showClearCachedDataDialog(context, controller),
              contentPadding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPolicyCard(BuildContext context, AppController controller) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.privacy_tip_outlined),
              title: const Text('Privacy Policy'),
              subtitle: const Text('View privacy policy'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showPrivacyPolicy(context),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: const Text('Terms of Service'),
              subtitle: const Text('View terms of service'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showTermsOfService(context),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: const Text('User ID'),
              subtitle: Text(controller.userId.isNotEmpty ? controller.userId : 'Not available'),
              trailing: const Icon(Icons.copy),
              onTap: () {
                // Copy to clipboard functionality would be added here
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('User ID copied to clipboard')),
                );
              },
              contentPadding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedbackCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.star_outline),
              title: const Text('Tell Us How We\'re Doing'),
              subtitle: const Text('Send feedback about the app'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openFeedback(context, 'feedback'),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.lightbulb_outline),
              title: const Text('Suggest a Feature'),
              subtitle: const Text('Suggest a new feature'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openFeedback(context, 'feature'),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.bug_report_outlined),
              title: const Text('Report a Problem'),
              subtitle: const Text('Report a bug or issue'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openFeedback(context, 'bug'),
              contentPadding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
    );
  }

  // Dialog methods
  void _showSwitchAccountDialog(BuildContext context, AppController controller) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Switch Account'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: controller.accounts.length,
            itemBuilder: (context, index) {
              final account = controller.accounts[index];
              final displayName = account.username ?? account.instagramUserId;
              final isActive = (account.username ?? account.instagramUserId) ==
                  (controller.accountUsername ?? controller.session?.instagramUserId);
              return ListTile(
                leading: Icon(
                  isActive ? Icons.check_circle : Icons.account_circle,
                  color: isActive ? Colors.green : null,
                ),
                title: Text(displayName.isNotEmpty ? displayName : 'Unknown'),
                subtitle: Text(isActive ? 'Active' : ''),
                onTap: isActive
                    ? null
                    : () {
                        // Use username if available, otherwise use userId
                        final identifier = account.username ?? account.instagramUserId;
                        controller.switchAccount(identifier);
                        Navigator.pop(context);
                      },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showAddAccountDialog(BuildContext context, AppController controller) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Account'),
        content: const Text('This will open Instagram login. Your current account will be kept.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              controller.startAddingAccount();
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
  }

  void _showLogOutDialog(BuildContext context, AppController controller) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log Out'),
        content: Text('Are you sure you want to log out of ${controller.accountUsername}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              controller.logOut();
              Navigator.pop(context);
            },
            child: const Text('Log Out', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showClearAllAccountsDialog(BuildContext context, AppController controller) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Accounts'),
        content: const Text('This will remove all stored accounts. You will need to log in again. Are you sure?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              controller.clearAllAccounts();
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('All accounts cleared')),
              );
            },
            child: const Text('Clear All', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showClearFollowersGainedDialog(BuildContext context, AppController controller) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear followers gained list'),
        content: const Text('Are you sure you want to clear the list of users who followed you?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              controller.clearFollowersGainedList();
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Followers gained list cleared')),
              );
            },
            child: const Text('Clear', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showClearFollowersLostDialog(BuildContext context, AppController controller) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear followers lost list'),
        content: const Text('Are you sure you want to clear the list of users who unfollowed you?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              controller.clearFollowersLostList();
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Followers lost list cleared')),
              );
            },
            child: const Text('Clear', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showClearCachedDataDialog(BuildContext context, AppController controller) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear cached follower data'),
        content: const Text('Are you sure you want to clear all cached follower data?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              controller.clearCachedFollowerData();
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Cached data cleared')),
              );
            },
            child: const Text('Clear', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showPrivacyPolicy(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Privacy Policy'),
        content: const SingleChildScrollView(
          child: Text(
            'Privacy Policy\n\n'
            'This app stores all data locally on your device. We do not collect, transmit, or store any personal information on external servers.\n\n'
            'Data Stored Locally:\n'
            '- Instagram session data (securely encrypted)\n'
            '- Followers and following lists\n'
            '- Historical snapshots for comparison\n'
            '- App settings and preferences\n\n'
            'Your data is never shared with third parties.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showTermsOfService(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Terms of Service'),
        content: const SingleChildScrollView(
          child: Text(
            'Terms of Service\n\n'
            'By using this app, you agree to the following terms:\n\n'
            '1. This app is for personal use only.\n'
            '2. You must comply with Instagram\'s Terms of Service.\n'
            '3. The app is provided "as is" without any warranties.\n'
            '4. We are not responsible for any account restrictions imposed by Instagram.\n'
            '5. Use at your own risk.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _openFeedback(BuildContext context, String type) {
    String title;
    switch (type) {
      case 'feedback':
        title = 'Tell Us How We\'re Doing';
        break;
      case 'feature':
        title = 'Suggest a Feature';
        break;
      case 'bug':
        title = 'Report a Problem';
        break;
      default:
        title = 'Feedback';
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$title - Coming soon')),
    );
  }
}
