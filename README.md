# Mobile Rental Management System (MRMS)

A comprehensive Flutter mobile application for managing rental properties in Uganda, specifically designed for the Kampala rental market.

## Project Overview

MRMS is a final year project developed for Ndejje University, Faculty of Science and Computing. The system aims to digitize and streamline rental property management by providing a mobile-first solution that integrates with Uganda's mobile money infrastructure.

## Features

### Core Functionality
- **User Management**: Support for Landlords, Tenants, and Caretakers
- **Property Management**: Add, view, and manage rental properties
- **Tenant Management**: Register tenants, track occupancy, and manage tenant records
- **Payment Tracking**: Monitor rent payments with mobile money integration (MTN & Airtel)
- **Maintenance Requests**: Report and track maintenance issues
- **Document Generation**: Generate legal documents (tenancy agreements, eviction notices, receipts)
- **Tenant Verification**: Integration with NIRA for national ID verification
- **Financial Reporting**: Generate reports and analytics

### Technical Features
- Firebase Authentication
- Cloud Firestore Database
- Mobile Money API Integration (MTN & Airtel)
- NIRA Verification API Integration
- PDF Document Generation
- Real-time Data Synchronization
- Cross-platform Support (Android & iOS)

## Technology Stack

- **Frontend**: Flutter (Dart)
- **Backend**: Firebase (Firestore, Authentication, Storage)
- **State Management**: Provider
- **Navigation**: GoRouter
- **Payment Integration**: Mobile Money APIs (MTN & Airtel)
- **Document Generation**: PDF package
- **Charts**: FL Chart

## Project Structure

```
lib/
├── models/          # Data models
│   ├── user_model.dart
│   ├── property_model.dart
│   ├── tenant_model.dart
│   ├── payment_model.dart
│   ├── maintenance_model.dart
│   └── document_model.dart
├── services/       # Business logic and API services
│   ├── auth_service.dart
│   ├── property_service.dart
│   ├── tenant_service.dart
│   ├── payment_service.dart
│   ├── mobile_money_service.dart
│   ├── maintenance_service.dart
│   ├── document_service.dart
│   └── nira_verification_service.dart
├── providers/      # State management
│   └── auth_provider.dart
├── screens/        # UI screens
│   ├── auth/
│   ├── home/
│   ├── properties/
│   ├── tenants/
│   ├── payments/
│   ├── maintenance/
│   ├── documents/
│   └── profile/
├── widgets/        # Reusable widgets
│   └── common/
└── utils/          # Utilities and constants
    ├── constants.dart
    └── app_router.dart
```

## Setup Instructions

### Prerequisites
- Flutter SDK (3.8.1 or higher)
- Dart SDK
- Android Studio / VS Code
- Firebase account
- Mobile Money API credentials (MTN & Airtel)
- NIRA API credentials (optional)

### Installation

1. **Clone the repository**
   ```bash
   git clone <repository-url>
   cd MRMS
   ```

2. **Install dependencies**
   ```bash
   flutter pub get
   ```

3. **Firebase Setup**
   - Create a Firebase project at https://console.firebase.google.com
   - Add Android and iOS apps to your Firebase project
   - Download configuration files:
     - `google-services.json` for Android (place in `android/app/`)
     - `GoogleService-Info.plist` for iOS (place in `ios/Runner/`)
   - Enable Firebase Authentication (Email/Password)
   - Enable Cloud Firestore

4. **Configure API Keys**
   - Update mobile money API endpoints in `lib/services/mobile_money_service.dart`
   - Update NIRA API endpoints in `lib/services/nira_verification_service.dart`
   - Add API keys securely (consider using environment variables)

5. **Run the application**
   ```bash
   flutter run
   ```

## Configuration

### Firebase Configuration
1. Enable Email/Password authentication in Firebase Console
2. Create Firestore database in test mode (for development)
3. Set up Firestore security rules
4. Configure Firebase Storage for document and image storage

### Mobile Money Integration
- Contact MTN and Airtel for API access
- Obtain API keys and endpoints
- Update service files with actual credentials

### NIRA Verification
- Contact NIRA for API access (if available)
- Update verification service with actual endpoints

## Development Status

This is a development version of the MRMS application. Current status:

- ✅ Project structure and architecture
- ✅ Data models
- ✅ Service layer implementation
- ✅ Authentication system
- ✅ Basic UI screens
- ⏳ Payment integration (requires API credentials)
- ⏳ Document generation (PDF templates)
- ⏳ Real-time data synchronization
- ⏳ Testing and deployment

## Authors

- **Tushemereirwe Margaret** (23/2/306/D/034)
- **Lukaye Titus Cryspus** (23/2/306/D/186)

## Supervisor

**Mr. Bazzeketa Datsun**

## Institution

Ndejje University  
Faculty of Science and Computing  
Kampala, Uganda

## License

This project is developed for academic purposes as part of a final year project.

## Acknowledgments

- Ndejje University, Faculty of Science and Computing
- Mr. Bazzeketa Datsun (Supervisor)
- Firebase team for excellent documentation
- Flutter community

## Support

For issues, questions, or contributions, please contact the development team.

---

**Note**: This application is designed specifically for the Ugandan rental market and integrates with local services (mobile money, NIRA). Some features may require local API access and credentials.
