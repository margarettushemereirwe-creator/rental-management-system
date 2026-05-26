import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../utils/constants.dart';
import '../../utils/app_bar_leading.dart';
import '../../providers/auth_provider.dart';
import '../../models/user_model.dart';
import '../../models/property_model.dart';
import '../../models/tenant_model.dart';
import '../../models/room_model.dart';
import '../../services/property_service.dart';
import '../../services/room_service.dart';
import '../../services/tenant_service.dart';

class AddTenantScreen extends StatefulWidget {
  const AddTenantScreen({super.key});

  @override
  State<AddTenantScreen> createState() => _AddTenantScreenState();
}

class _AddTenantScreenState extends State<AddTenantScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _rentController = TextEditingController();
  final _ninController = TextEditingController();
  final _residenceController = TextEditingController();
  final _starterPasswordController = TextEditingController();
  bool _isSaving = false;

  PropertyModel? _selectedProperty;
  RoomModel? _selectedRoom;
  String? _gender;
  DateTime? _dateOfBirth;
  final _disabilitiesController = TextEditingController();
  final _healthComplicationsController = TextEditingController();
  final _nextOfKinNameController = TextEditingController();
  final _nextOfKinPhoneController = TextEditingController();
  final _nextOfKinAddressController = TextEditingController();

  final _propertyService = PropertyService();
  final _roomService = RoomService();
  final _tenantService = TenantService();

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _rentController.dispose();
    _ninController.dispose();
    _residenceController.dispose();
    _starterPasswordController.dispose();
    _disabilitiesController.dispose();
    _healthComplicationsController.dispose();
    _nextOfKinNameController.dispose();
    _nextOfKinPhoneController.dispose();
    _nextOfKinAddressController.dispose();
    super.dispose();
  }

  bool get _needsRoomSelection {
    if (_selectedProperty == null) return false;
    final type = _selectedProperty!.type;
    return type == PropertyType.apartment ||
        type == PropertyType.hostel ||
        type == PropertyType.commercial;
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.currentUser;
    if (user == null || user.role != UserRole.landlord) return;

    if (_selectedProperty == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please select a property'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (_needsRoomSelection && _selectedRoom == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please select a free room for this tenant'),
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
      final property = _selectedProperty!;

      final unitNumber = _needsRoomSelection
          ? (_selectedRoom?.name ?? '')
          : property.type == PropertyType.singleRoom
              ? 'Unit 1'
              : 'House';

      final email = _emailController.text.trim();
      final tenant = TenantModel(
        id: '',
        userId: '', // linked when tenant activates account with email + starter password
        propertyId: property.id,
        landlordId: user.id,
        unitNumber: unitNumber,
        moveInDate: DateTime.now(),
        monthlyRent: _rentController.text.isEmpty
            ? property.rentAmount
            : double.parse(_rentController.text),
        currency: 'UGX',
        status: TenantStatus.active,
        nationalId: _ninController.text.trim().isEmpty
            ? null
            : _ninController.text.trim(),
        niraVerificationStatus: null,
        emergencyContact: null,
        emergencyContactPhone: null,
        additionalInfo: {
          'fullName': _fullNameController.text.trim(),
          'email': email,
          'phoneNumber': _phoneController.text.trim(),
          'formerResidence': _residenceController.text.trim(),
          'starterPassword': _starterPasswordController.text.trim(),
        },
        gender: _gender,
        dateOfBirth: _dateOfBirth,
        disabilities: _disabilitiesController.text.trim().isEmpty
            ? null
            : _disabilitiesController.text.trim(),
        healthComplications: _healthComplicationsController.text.trim().isEmpty
            ? null
            : _healthComplicationsController.text.trim(),
        nextOfKinName: _nextOfKinNameController.text.trim().isEmpty
            ? null
            : _nextOfKinNameController.text.trim(),
        nextOfKinPhone: _nextOfKinPhoneController.text.trim().isEmpty
            ? null
            : _nextOfKinPhoneController.text.trim(),
        nextOfKinAddress: _nextOfKinAddressController.text.trim().isEmpty
            ? null
            : _nextOfKinAddressController.text.trim(),
        createdAt: DateTime.now(),
        tenantEmail: email.isEmpty ? null : email.toLowerCase(),
      );

      await _tenantService.createTenant(tenant);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tenant added successfully'),
          backgroundColor: AppColors.success,
        ),
      );
      context.pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to add tenant: $e'),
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
          title: const Text('Add Tenant'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
        leading: buildBackLeading(context),
        ),
        body: Padding(
            padding: const EdgeInsets.all(AppSizes.paddingLarge),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 64,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(height: AppSizes.paddingMedium),
                Text(
                  'Only landlords can add tenants.',
                  style: AppTextStyles.heading3.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Tenant'),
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

          final properties = snapshot.data ?? [];

          // Ensure the dropdown's selected value always matches one of the
          // current PropertyModel instances from the stream.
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
                      prefixIcon: const Icon(Icons.home_work),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppSizes.borderRadius),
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
                        _selectedRoom = null;
                        if (value != null) {
                          _rentController.text = value.rentAmount.toStringAsFixed(0);
                        }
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

                  if (_needsRoomSelection && _selectedProperty != null)
                    StreamBuilder<List<RoomModel>>(
                      stream: _roomService
                          .getFreeRoomsByProperty(_selectedProperty!.id),
                      builder: (context, roomSnapshot) {
                        if (roomSnapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(
                                vertical: AppSizes.paddingMedium),
                            child: LinearProgressIndicator(),
                          );
                        }

                        // Deduplicate by id so dropdown has unique values
                        final rawRooms = roomSnapshot.data ?? [];
                        final seenIds = <String>{};
                        final rooms = rawRooms
                            .where((r) => seenIds.add(r.id))
                            .toList();

                        if (rooms.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.only(
                                bottom: AppSizes.paddingMedium),
                            child: Text(
                              'No free rooms available in this property.',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.error,
                              ),
                            ),
                          );
                        }

                        // Use the room from current list that matches selection (by id)
                        // so dropdown value is the same instance as one of the items
                        RoomModel? effectiveSelectedRoom;
                        if (_selectedRoom != null) {
                          try {
                            effectiveSelectedRoom = rooms
                                .firstWhere(
                                    (r) => r.id == _selectedRoom!.id);
                          } catch (_) {
                            effectiveSelectedRoom = null;
                            // Clear stale selection when room no longer in list
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) setState(() => _selectedRoom = null);
                            });
                          }
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: AppSizes.paddingMedium),
                            DropdownButtonFormField<RoomModel>(
                              isExpanded: true,
                              initialValue: effectiveSelectedRoom,
                              decoration: InputDecoration(
                                labelText: 'Room / Unit',
                                prefixIcon:
                                    const Icon(Icons.meeting_room_outlined),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                      AppSizes.borderRadius),
                                ),
                              ),
                              items: rooms.map((room) {
                                return DropdownMenuItem(
                                  value: room,
                                  child: Text(
                                    room.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (value) {
                                setState(() {
                                  _selectedRoom = value;
                                });
                              },
                              validator: (value) {
                                if (_needsRoomSelection && value == null) {
                                  return 'Please select a room';
                                }
                                return null;
                              },
                            ),
                          ],
                        );
                      },
                    ),

                  const SizedBox(height: AppSizes.paddingMedium),

                  TextFormField(
                    controller: _fullNameController,
                    decoration: InputDecoration(
                      labelText: 'Tenant Full Name',
                      prefixIcon: const Icon(Icons.person_outline),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter tenant name';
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
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'Phone Number',
                      prefixIcon: const Icon(Icons.phone_outlined),
                      hintText: '256700000000',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppSizes.borderRadius),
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
                    controller: _ninController,
                    keyboardType: TextInputType.text,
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
                    controller: _residenceController,
                    keyboardType: TextInputType.text,
                    decoration: InputDecoration(
                      labelText: 'Former Place of Residence',
                      prefixIcon: const Icon(Icons.home_outlined),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter former residence';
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
                      prefixIcon: const Icon(Icons.lock_outlined),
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

                  TextFormField(
                    controller: _rentController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Monthly Rent (UGX)',
                      prefixIcon: const Icon(Icons.attach_money),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppSizes.borderRadius),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return null; // will fall back to property rent
                      }
                      if (double.tryParse(value) == null ||
                          double.parse(value) < 0) {
                        return 'Invalid amount';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSizes.paddingLarge),

                  ElevatedButton(
                    onPressed: _isSaving ? null : _handleSubmit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppSizes.borderRadius),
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
                            'Add Tenant',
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

