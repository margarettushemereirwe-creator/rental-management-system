import '../models/tenant_model.dart';
import '../models/caretaker_model.dart';

enum TenantSortOption {
  nameAz,
  nameZa,
  gender,
  timeNewest,
  timeOldest,
}

enum CaretakerSortOption {
  nameAz,
  nameZa,
  gender,
  timeNewest,
  timeOldest,
}

enum GenderFilter {
  all,
  male,
  female,
  other,
}

extension TenantSortOptionX on TenantSortOption {
  String get label {
    switch (this) {
      case TenantSortOption.nameAz:
        return 'Name A–Z';
      case TenantSortOption.nameZa:
        return 'Name Z–A';
      case TenantSortOption.gender:
        return 'Gender';
      case TenantSortOption.timeNewest:
        return 'Time at property (newest)';
      case TenantSortOption.timeOldest:
        return 'Time at property (oldest)';
    }
  }
}

extension CaretakerSortOptionX on CaretakerSortOption {
  String get label {
    switch (this) {
      case CaretakerSortOption.nameAz:
        return 'Name A–Z';
      case CaretakerSortOption.nameZa:
        return 'Name Z–A';
      case CaretakerSortOption.gender:
        return 'Gender';
      case CaretakerSortOption.timeNewest:
        return 'Time at property (newest)';
      case CaretakerSortOption.timeOldest:
        return 'Time at property (oldest)';
    }
  }
}

extension GenderFilterX on GenderFilter {
  String get label {
    switch (this) {
      case GenderFilter.all:
        return 'All';
      case GenderFilter.male:
        return 'Male';
      case GenderFilter.female:
        return 'Female';
      case GenderFilter.other:
        return 'Other';
    }
  }
}

String _tenantDisplayName(TenantModel t) =>
    t.additionalInfo?['fullName']?.toString() ?? t.tenantEmail ?? '';

String _tenantSearchable(TenantModel t) {
  final name = _tenantDisplayName(t).toLowerCase();
  final email = (t.tenantEmail ?? t.additionalInfo?['email']?.toString() ?? '').toLowerCase();
  final phone = (t.additionalInfo?['phoneNumber']?.toString() ?? '').toLowerCase();
  final unit = (t.unitNumber).toLowerCase();
  return '$name $email $phone $unit';
}

List<TenantModel> searchAndFilterTenants(
  List<TenantModel> list, {
  required String searchQuery,
  required GenderFilter genderFilter,
  required TenantSortOption sortOption,
}) {
  var result = list;
  final q = searchQuery.trim().toLowerCase();
  if (q.isNotEmpty) {
    result = result.where((t) => _tenantSearchable(t).contains(q)).toList();
  }
  if (genderFilter != GenderFilter.all) {
    final g = genderFilter == GenderFilter.male
        ? 'male'
        : genderFilter == GenderFilter.female
            ? 'female'
            : 'other';
    result = result.where((t) => (t.gender ?? '').toLowerCase() == g).toList();
  }
  result = List<TenantModel>.from(result);
  switch (sortOption) {
    case TenantSortOption.nameAz:
      result.sort((a, b) => _tenantDisplayName(a).toLowerCase().compareTo(_tenantDisplayName(b).toLowerCase()));
      break;
    case TenantSortOption.nameZa:
      result.sort((a, b) => _tenantDisplayName(b).toLowerCase().compareTo(_tenantDisplayName(a).toLowerCase()));
      break;
    case TenantSortOption.gender:
      result.sort((a, b) => (a.gender ?? '').toLowerCase().compareTo((b.gender ?? '').toLowerCase()));
      break;
    case TenantSortOption.timeNewest:
      result.sort((a, b) => b.moveInDate.compareTo(a.moveInDate));
      break;
    case TenantSortOption.timeOldest:
      result.sort((a, b) => a.moveInDate.compareTo(b.moveInDate));
      break;
  }
  return result;
}

String _caretakerSearchable(CaretakerModel c) {
  final name = (c.fullName).toLowerCase();
  final email = (c.email).toLowerCase();
  final phone = (c.phoneNumber).toLowerCase();
  return '$name $email $phone';
}

List<CaretakerModel> searchAndFilterCaretakers(
  List<CaretakerModel> list, {
  required String searchQuery,
  required GenderFilter genderFilter,
  required CaretakerSortOption sortOption,
}) {
  var result = list;
  final q = searchQuery.trim().toLowerCase();
  if (q.isNotEmpty) {
    result = result.where((c) => _caretakerSearchable(c).contains(q)).toList();
  }
  if (genderFilter != GenderFilter.all) {
    final g = genderFilter == GenderFilter.male
        ? 'male'
        : genderFilter == GenderFilter.female
            ? 'female'
            : 'other';
    result = result.where((c) => (c.gender ?? '').toLowerCase() == g).toList();
  }
  result = List<CaretakerModel>.from(result);
  switch (sortOption) {
    case CaretakerSortOption.nameAz:
      result.sort((a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()));
      break;
    case CaretakerSortOption.nameZa:
      result.sort((a, b) => b.fullName.toLowerCase().compareTo(a.fullName.toLowerCase()));
      break;
    case CaretakerSortOption.gender:
      result.sort((a, b) => (a.gender ?? '').toLowerCase().compareTo((b.gender ?? '').toLowerCase()));
      break;
    case CaretakerSortOption.timeNewest:
      result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      break;
    case CaretakerSortOption.timeOldest:
      result.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      break;
  }
  return result;
}
