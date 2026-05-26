import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../utils/constants.dart';
import '../../utils/app_bar_leading.dart';
import '../../widgets/common/app_drawer.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  static const String _note =
      'Need help with MRMS? Whether you have questions about rent, '
      'maintenance, documents, or payments—or you want to report a bug or '
      'suggestion—the support team is here for landlords, caretakers, and tenants. '
      'Reach out using the contacts below during business hours; we will get back '
      'to you as soon as we can.';

  static const List<_Contact> _contacts = [
    _Contact(
      name: 'Titus',
      phone: '+256700652007',
      email: 'tituscryspus@gmail.com',
    ),
    _Contact(
      name: 'Margaret',
      phone: '+256756544057',
      email: 'marytooshi@gmail.com',
    ),
  ];

  Future<void> _launchUri(BuildContext context, Uri uri) async {
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open link')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open link')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & Support'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
      ),
      drawer: const AppDrawer(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSizes.paddingLarge),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('We are here to help', style: AppTextStyles.heading3),
            const SizedBox(height: AppSizes.paddingMedium),
            Text(
              _note,
              style: AppTextStyles.bodyMedium.copyWith(height: 1.45),
            ),
            const SizedBox(height: AppSizes.paddingLarge),
            Text('Contact us', style: AppTextStyles.heading3),
            const SizedBox(height: AppSizes.paddingMedium),
            ..._contacts.map((c) => _ContactCard(
                  contact: c,
                  onPhone: () => _launchUri(
                    context,
                    Uri.parse('tel:${c.phone.replaceAll(' ', '')}'),
                  ),
                  onEmail: () => _launchUri(
                    context,
                    Uri.parse('mailto:${c.email}'),
                  ),
                )),
          ],
        ),
      ),
    );
  }
}

class _Contact {
  final String name;
  final String phone;
  final String email;

  const _Contact({
    required this.name,
    required this.phone,
    required this.email,
  });
}

class _ContactCard extends StatelessWidget {
  final _Contact contact;
  final VoidCallback onPhone;
  final VoidCallback onEmail;

  const _ContactCard({
    required this.contact,
    required this.onPhone,
    required this.onEmail,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSizes.paddingMedium),
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.paddingMedium),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(contact.name, style: AppTextStyles.heading3.copyWith(fontSize: 18)),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.phone_outlined, color: AppColors.primary),
              title: SelectableText(
                contact.phone,
                style: AppTextStyles.bodyMedium,
              ),
              trailing: TextButton(
                onPressed: onPhone,
                child: const Text('Call'),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.email_outlined, color: AppColors.primary),
              title: SelectableText(
                contact.email,
                style: AppTextStyles.bodyMedium,
              ),
              trailing: TextButton(
                onPressed: onEmail,
                child: const Text('Email'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
