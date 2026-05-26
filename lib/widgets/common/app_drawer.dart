import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../providers/auth_provider.dart';
import '../../utils/constants.dart';
import '../../utils/confirm_dialog.dart';
import '../../models/user_model.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;
    final role = user?.role ?? UserRole.tenant;
    final bool isLandlord = role == UserRole.landlord;
    final bool isCaretaker = role == UserRole.caretaker;
    final bool isTenant = role == UserRole.tenant;

    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(
              color: AppColors.primary,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: AppColors.surface,
                  child: Text(
                    user?.fullName.substring(0, 1).toUpperCase() ?? 'U',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  user?.fullName ?? 'User',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  user?.role.displayName ?? '',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.dashboard),
            title: const Text('Dashboard'),
            onTap: () {
              context.pop();
              context.go('/dashboard');
            },
          ),
          if (isLandlord || isCaretaker)
            ListTile(
              leading: const Icon(Icons.home_work),
              title: Text(isCaretaker ? 'My Property' : 'Properties'),
              onTap: () {
                context.pop();
                context.go('/properties');
              },
            ),
          if (isLandlord || isCaretaker)
            ListTile(
              leading: const Icon(Icons.people),
              title: const Text('Tenants'),
              onTap: () {
                context.pop();
                context.go('/tenants');
              },
            ),
          if (isLandlord)
            ListTile(
              leading: const Icon(Icons.support_agent),
              title: const Text('Caretakers'),
              onTap: () {
                context.pop();
                context.go('/caretakers');
              },
            ),
          if (isLandlord)
            ListTile(
              leading: const Icon(Icons.list_alt),
              title: const Text('Details'),
              onTap: () {
                context.pop();
                context.go('/details');
              },
            ),
          if (isLandlord)
            ListTile(
              leading: const Icon(Icons.archive_outlined),
              title: const Text('Old documents'),
              onTap: () {
                context.pop();
                context.go('/old-documents');
              },
            ),
          ListTile(
            leading: const Icon(Icons.payment),
            title: const Text('Payments'),
            onTap: () {
              context.pop();
              context.go('/payments');
            },
          ),
          if (isLandlord || isCaretaker)
            ListTile(
              leading: const Icon(Icons.analytics_outlined),
              title: const Text('Reports'),
              onTap: () {
                context.pop();
                context.go('/reports');
              },
            ),
          if (isTenant)
            ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: const Text('Receipts'),
              onTap: () {
                context.pop();
                context.go('/receipts');
              },
            ),
          ListTile(
            leading: const Icon(Icons.build),
            title: const Text('Maintenance'),
            onTap: () {
              context.pop();
              context.go('/maintenance');
            },
          ),
          ListTile(
            leading: const Icon(Icons.campaign_outlined),
            title: const Text('Announcements'),
            onTap: () {
              context.pop();
              context.go('/announcements');
            },
          ),
          ListTile(
            leading: const Icon(Icons.description),
            title: const Text('Documents'),
            onTap: () {
              context.pop();
              context.go('/documents');
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text('Profile'),
            onTap: () {
              context.pop();
              context.go('/profile');
            },
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Logout'),
            onTap: () async {
              final confirmed = await showConfirmDialog(
                context,
                title: 'Log out',
                message: 'Do you really want to log out?',
                confirmLabel: 'Log out',
                isDestructive: true,
              );
              if (confirmed && context.mounted) {
                context.pop();
                await authProvider.signOut();
                if (context.mounted) context.go('/login');
              }
            },
          ),
        ],
      ),
    );
  }
}









