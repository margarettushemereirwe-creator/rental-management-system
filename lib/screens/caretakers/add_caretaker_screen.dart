import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../models/caretaker_model.dart';
import '../../models/property_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/caretaker_service.dart';
import '../../services/property_service.dart';
import '../../utils/constants.dart';
import '../../utils/app_bar_leading.dart';

class AddCaretakerScreen extends StatefulWidget {
  const AddCaretakerScreen({super.key});

  @override
  State<AddCaretakerScreen> createState() => _AddCaretakerScreenState();
}

class _AddCaretakerScreenState extends State<AddCaretakerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _ninController = TextEditingController();
  final _starterPasswordController = TextEditingController();

  final _propertyService = PropertyService();
  final _caretakerService = CaretakerService();

  PropertyModel? _selectedProperty;
  File? _idImageFile;
  bool _isSaving = false;
  String? _gender;
  DateTime? _dateOfBirth;
  final _disabilitiesController = TextEditingController();
  final _healthComplicationsController = TextEditingController();
  final _nextOfKinNameController = TextEditingController();
  final _nextOfKinPhoneController = TextEditingController();
  final _nextOfKinAddressController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _ninController.dispose();
    _starterPasswordController.dispose();
    _disabilitiesController.dispose();
    _healthComplicationsController.dispose();
    _nextOfKinNameController.dispose();
    _nextOfKinPhoneController.dispose();
    _nextOfKinAddressController.dispose();
    super.dispose();
  }

  Future<void> _pickIdImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() {
        _idImageFile = File(picked.path);
      });
    }
  }

  Future<String?> _uploadIdImage(String landlordId) async {
    if (_idImageFile == null) return null;
    try {
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('caretaker_ids')
          .child('$landlordId-${DateTime.now().millisecondsSinceEpoch}.jpg');
      await storageRef.putFile(_idImageFile!);
      return await storageRef.getDownloadURL();
    } catch (_) {
      return null;
    }
  }

  Future<void> _handleSubmit(UserModel landlord) async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    if (_selectedProperty == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please select a property'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    if (_dateOfBirth == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select date of birth'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final idImageUrl = await _uploadIdImage(landlord.id);

      final email = _emailController.text.trim();
      final caretaker = CaretakerModel(
        id: '',
        landlordId: landlord.id,
        propertyId: _selectedProperty!.id,
        fullName: _nameController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
        email: email,
        nin: _ninController.text.trim(),
        idImageUrl: idImageUrl,
        gender: _gender,
        dateOfBirth: _dateOfBirth,
        disabilities: _disabilitiesController.text.trim().isEmpty ? null : _disabilitiesController.text.trim(),
        healthComplications: _healthComplicationsController.text.trim().isEmpty ? null : _healthComplicationsController.text.trim(),
        nextOfKinName: _nextOfKinNameController.text.trim().isEmpty ? null : _nextOfKinNameController.text.trim(),
        nextOfKinPhone: _nextOfKinPhoneController.text.trim().isEmpty ? null : _nextOfKinPhoneController.text.trim(),
        nextOfKinAddress: _nextOfKinAddressController.text.trim().isEmpty ? null : _nextOfKinAddressController.text.trim(),
        createdAt: DateTime.now(),
        caretakerEmail: email.isEmpty ? null : email.toLowerCase(),
      );

      await _caretakerService.createCaretaker(caretaker);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Caretaker added successfully'),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to add caretaker: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    if (user == null || user.role != UserRole.landlord) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Add Caretaker'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
        leading: buildBackLeading(context),
        ),
        body: Padding(
            padding: const EdgeInsets.all(AppSizes.paddingLarge),
            child: Text(
              'Only landlords can add caretakers.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Caretaker'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: buildBackLeading(context),
      ),
      body: StreamBuilder<List<PropertyModel>>(
        stream: _propertyService.getPropertiesByLandlord(user.id),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final rawProperties = snapshot.data ?? [];
          final seenIds = <String>{};
          final properties = rawProperties
              .where((p) => seenIds.add(p.id))
              .toList();

          PropertyModel? effectiveSelectedProperty;
          if (_selectedProperty != null) {
            try {
              effectiveSelectedProperty = properties
                  .firstWhere((p) => p.id == _selectedProperty!.id);
            } catch (_) {
              effectiveSelectedProperty = null;
            }
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppSizes.paddingLarge),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<PropertyModel>(
                    isExpanded: true,
                    initialValue: effectiveSelectedProperty,
                    decoration: InputDecoration(
                      labelText: 'Property',
                      prefixIcon: const Icon(Icons.home_work_outlined),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                    items: properties.map((p) {
                      return DropdownMenuItem(
                        value: p,
                        child: Text(
                          '${p.name} • ${p.location}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedProperty = value;
                      });
                    },
                    validator: (value) {
                      if (value == null) {
                        return 'Please select a property';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSizes.paddingMedium),

                  TextFormField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      labelText: 'Full Name',
                      prefixIcon: const Icon(Icons.person_outline),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSizes.paddingMedium),

                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'Phone Number',
                      prefixIcon: const Icon(Icons.phone_outlined),
                      hintText: '256700000000',
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter phone number';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSizes.paddingMedium),

                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Email',
                      prefixIcon: const Icon(Icons.email_outlined),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter email';
                      }
                      if (!value.contains('@')) {
                        return 'Please enter a valid email';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSizes.paddingMedium),

                  TextFormField(
                    controller: _ninController,
                    decoration: InputDecoration(
                      labelText: 'National ID (NIN)',
                      prefixIcon: const Icon(Icons.badge_outlined),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter NIN';
                      }
                      if (value.length < 10) {
                        return 'NIN seems too short';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSizes.paddingMedium),

                  DropdownButtonFormField<String>(
                    initialValue: _gender,
                    decoration: InputDecoration(
                      labelText: 'Gender',
                      prefixIcon: const Icon(Icons.wc_outlined),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'male', child: Text('Male')),
                      DropdownMenuItem(value: 'female', child: Text('Female')),
                      DropdownMenuItem(value: 'other', child: Text('Other')),
                    ],
                    onChanged: (value) => setState(() => _gender = value),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please select gender';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSizes.paddingMedium),

                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Date of birth'),
                    subtitle: Text(
                      _dateOfBirth == null
                          ? 'Tap to select'
                          : '${_dateOfBirth!.day}/${_dateOfBirth!.month}/${_dateOfBirth!.year}',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: _dateOfBirth == null
                            ? AppColors.textSecondary
                            : null,
                      ),
                    ),
                    trailing: const Icon(Icons.calendar_today_outlined),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _dateOfBirth ?? DateTime(2000),
                        firstDate: DateTime(1920),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) setState(() => _dateOfBirth = picked);
                    },
                  ),
                  const SizedBox(height: AppSizes.paddingSmall),

                  TextFormField(
                    controller: _disabilitiesController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Disabilities (if any)',
                      hintText: 'Leave blank if none',
                      prefixIcon: const Icon(Icons.accessible_outlined),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSizes.paddingMedium),

                  TextFormField(
                    controller: _healthComplicationsController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Health complications (if any)',
                      hintText: 'Leave blank if none',
                      prefixIcon: const Icon(Icons.medical_services_outlined),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSizes.paddingMedium),

                  Text(
                    'Next of kin',
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSizes.paddingSmall),
                  TextFormField(
                    controller: _nextOfKinNameController,
                    decoration: InputDecoration(
                      labelText: 'Next of kin - Name',
                      prefixIcon: const Icon(Icons.person_outline),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter next of kin name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSizes.paddingMedium),
                  TextFormField(
                    controller: _nextOfKinPhoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'Next of kin - Phone number',
                      prefixIcon: const Icon(Icons.phone_outlined),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter next of kin phone number';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSizes.paddingMedium),
                  TextFormField(
                    controller: _nextOfKinAddressController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'Next of kin - Address',
                      prefixIcon: const Icon(Icons.location_on_outlined),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter next of kin address';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSizes.paddingMedium),

                  TextFormField(
                    controller: _starterPasswordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: 'Starter Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter a starter password';
                      }
                      if (value.length < 6) {
                        return 'Password must be at least 6 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSizes.paddingMedium),

                  OutlinedButton.icon(
                    onPressed: _pickIdImage,
                    icon: const Icon(Icons.image_outlined),
                    label: Text(
                      _idImageFile == null
                          ? 'Attach National ID image'
                          : 'ID image selected',
                    ),
                  ),
                  const SizedBox(height: AppSizes.paddingLarge),

                  ElevatedButton(
                    onPressed: _isSaving ? null : () => _handleSubmit(user),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Text(
                            'Add Caretaker',
                            style: AppTextStyles.button,
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}