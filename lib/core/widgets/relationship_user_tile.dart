import 'package:flutter/material.dart';

import '../../features/instagram/instagram_models.dart';

class RelationshipUserTile extends StatelessWidget {
  const RelationshipUserTile({
    super.key,
    required this.user,
  });

  final InstagramRelationshipUser user;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: CircleAvatar(
        backgroundImage: user.profilePictureUrl != null &&
                user.profilePictureUrl!.isNotEmpty
            ? NetworkImage(user.profilePictureUrl!)
            : null,
        child: user.profilePictureUrl == null || user.profilePictureUrl!.isEmpty
            ? Text(user.username.characters.first.toUpperCase())
            : null,
      ),
      title: Text(
        user.username,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (user.fullName != null && user.fullName!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(user.fullName!),
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              if (user.isPrivate)
                _Badge(
                  label: 'Private',
                  icon: Icons.lock_outline,
                ),
              if (user.isVerified)
                _Badge(
                  label: 'Verified',
                  icon: Icons.verified_outlined,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.icon,
  });

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 14, color: colorScheme.onSurfaceVariant),
            const SizedBox(width: 4),
            Text(label),
          ],
        ),
      ),
    );
  }
}
