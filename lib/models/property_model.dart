class PropertyModel {
  final String id;
  final String landlordId;
  final String name;
  final String address;
  final String location; // e.g., "Mengo, Balintuma Road"
  final PropertyType type;
  final int numberOfUnits;
  final double rentAmount;
  final String currency;
  final String? description;
  final List<String> images;
  final String? logoUrl;
  final PropertyStatus status;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final Map<String, dynamic>? amenities;
  final String? caretakerId;

  PropertyModel({
    required this.id,
    required this.landlordId,
    required this.name,
    required this.address,
    required this.location,
    required this.type,
    required this.numberOfUnits,
    required this.rentAmount,
    this.currency = 'UGX',
    this.description,
    this.images = const [],
    this.logoUrl,
    this.status = PropertyStatus.available,
    required this.createdAt,
    this.updatedAt,
    this.amenities,
    this.caretakerId,
  });

  factory PropertyModel.fromMap(Map<String, dynamic> map, String id) {
    return PropertyModel(
      id: id,
      landlordId: map['landlordId'] ?? '',
      name: map['name'] ?? '',
      address: map['address'] ?? '',
      location: map['location'] ?? '',
      type: PropertyType.fromString(map['type'] ?? 'apartment'),
      numberOfUnits: map['numberOfUnits'] ?? 1,
      rentAmount: (map['rentAmount'] ?? 0).toDouble(),
      currency: map['currency'] ?? 'UGX',
      description: map['description'],
      images: List<String>.from(map['images'] ?? []),
      logoUrl: map['logoUrl'],
      status: PropertyStatus.fromString(map['status'] ?? 'available'),
      createdAt: map['createdAt']?.toDate() ?? DateTime.now(),
      updatedAt: map['updatedAt']?.toDate(),
      amenities: map['amenities'],
      caretakerId: map['caretakerId'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'landlordId': landlordId,
      'name': name,
      'address': address,
      'location': location,
      'type': type.toString(),
      'numberOfUnits': numberOfUnits,
      'rentAmount': rentAmount,
      'currency': currency,
      'description': description,
      'images': images,
      'logoUrl': logoUrl,
      'status': status.toString(),
      'createdAt': createdAt,
      'updatedAt': updatedAt ?? DateTime.now(),
      'amenities': amenities,
      'caretakerId': caretakerId,
    };
  }

  PropertyModel copyWith({
    String? id,
    String? landlordId,
    String? name,
    String? address,
    String? location,
    PropertyType? type,
    int? numberOfUnits,
    double? rentAmount,
    String? currency,
    String? description,
    List<String>? images,
    String? logoUrl,
    PropertyStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
    Map<String, dynamic>? amenities,
    String? caretakerId,
  }) {
    return PropertyModel(
      id: id ?? this.id,
      landlordId: landlordId ?? this.landlordId,
      name: name ?? this.name,
      address: address ?? this.address,
      location: location ?? this.location,
      type: type ?? this.type,
      numberOfUnits: numberOfUnits ?? this.numberOfUnits,
      rentAmount: rentAmount ?? this.rentAmount,
      currency: currency ?? this.currency,
      description: description ?? this.description,
      images: images ?? this.images,
      logoUrl: logoUrl ?? this.logoUrl,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      amenities: amenities ?? this.amenities,
      caretakerId: caretakerId ?? this.caretakerId,
    );
  }
}

enum PropertyType {
  singleRoom,
  apartment,
  hostel,
  house,
  commercial;

  static PropertyType fromString(String value) {
    switch (value.toLowerCase()) {
      case 'singleroom':
      case 'single_room':
        return PropertyType.singleRoom;
      case 'apartment':
        return PropertyType.apartment;
      case 'hostel':
        return PropertyType.hostel;
      case 'house':
        return PropertyType.house;
      case 'commercial':
        return PropertyType.commercial;
      default:
        return PropertyType.apartment;
    }
  }

  @override
  String toString() {
    switch (this) {
      case PropertyType.singleRoom:
        return 'singleRoom';
      case PropertyType.apartment:
        return 'apartment';
      case PropertyType.hostel:
        return 'hostel';
      case PropertyType.house:
        return 'house';
      case PropertyType.commercial:
        return 'commercial';
    }
  }

  String get displayName {
    switch (this) {
      case PropertyType.singleRoom:
        return 'Single Room';
      case PropertyType.apartment:
        return 'Apartment';
      case PropertyType.hostel:
        return 'Hostel';
      case PropertyType.house:
        return 'House';
      case PropertyType.commercial:
        return 'Commercial';
    }
  }
}

enum PropertyStatus {
  available,
  occupied,
  maintenance,
  unavailable;

  static PropertyStatus fromString(String value) {
    switch (value.toLowerCase()) {
      case 'available':
        return PropertyStatus.available;
      case 'occupied':
        return PropertyStatus.occupied;
      case 'maintenance':
        return PropertyStatus.maintenance;
      case 'unavailable':
        return PropertyStatus.unavailable;
      default:
        return PropertyStatus.available;
    }
  }

  @override
  String toString() {
    switch (this) {
      case PropertyStatus.available:
        return 'available';
      case PropertyStatus.occupied:
        return 'occupied';
      case PropertyStatus.maintenance:
        return 'maintenance';
      case PropertyStatus.unavailable:
        return 'unavailable';
    }
  }
}









