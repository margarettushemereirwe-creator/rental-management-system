import 'package:flutter/material.dart';

import '../../models/property_model.dart';
import '../../models/user_model.dart';
import '../../services/property_rent_service.dart';
import '../../utils/constants.dart';

/// Lets the landlord set a new default monthly rent for a property, update all active tenants, and notify via announcements.
Future<void> showAdjustPropertyRentDialog(
  BuildContext parentContext, {
  required PropertyModel property,
  required UserModel landlord,
}) async {
  final messenger = ScaffoldMessenger.of(parentContext);
  final controller = TextEditingController(
    text: property.rentAmount.toStringAsFixed(0),
  );
  final formKey = GlobalKey<FormState>();
  var loading = false;

  try {
  await showDialog<void>(
    context: parentContext,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (_, setLocal) {
          return AlertDialog(
            title: const Text('Adjust monthly rent'),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      property.name,
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Current default: ${property.rentAmount.toStringAsFixed(0)} '
                      '${property.currency}/month',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'All active tenants on this property will have their monthly rent '
                      'updated. Tenants and the caretaker will get an announcement.',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: controller,
                      enabled: !loading,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'New monthly rent (${property.currency})',
                        border: const OutlineInputBorder(),
                      ),
                      validator: (v) {
                        final t = v?.trim() ?? '';
                        if (t.isEmpty) return 'Enter an amount';
                        final n = double.tryParse(t.replaceAll(',', ''));
                        if (n == null) return 'Invalid number';
                        if (n < 0) return 'Cannot be negative';
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: loading ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: loading
                    ? null
                    : () async {
                        if (!(formKey.currentState?.validate() ?? false)) return;
                        final newRent = double.parse(
                          controller.text.trim().replaceAll(',', ''),
                        );
                        setLocal(() => loading = true);
                        try {
                          await PropertyRentService().applyRentChange(
                            property: property,
                            newRentAmount: newRent,
                            landlordUserId: landlord.id,
                            landlordDisplayName: landlord.fullName,
                          );
                          if (ctx.mounted) {
                            Navigator.of(ctx).pop();
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Rent updated for the property and active tenants. '
                                  'Announcement sent.',
                                ),
                              ),
                            );
                          }
                        } catch (e) {
                          setLocal(() => loading = false);
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(content: Text('$e')),
                            );
                          }
                        }
                      },
                child: loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save'),
              ),
            ],
          );
        },
      );
    },
  );
  } finally {
    controller.dispose();
  }
}
