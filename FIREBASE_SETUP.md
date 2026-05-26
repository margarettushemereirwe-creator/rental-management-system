# Firebase Setup Guide for MRMS

This guide will help you set up Firebase for the Mobile Rental Management System (MRMS).

## Step 1: Create Firebase Project

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Click "Add project" or select an existing project
3. Enter project name: "MRMS" (or your preferred name)
4. Follow the setup wizard:
   - Enable Google Analytics (optional but recommended)
   - Select or create a Google Analytics account

## Step 2: Add Android App

1. In Firebase Console, click the Android icon (or "Add app")
2. Register your Android app:
   - **Package name**: Check `android/app/build.gradle.kts` for `applicationId`
   - **App nickname**: MRMS Android (optional)
   - **Debug signing certificate**: Optional for now
3. Download `google-services.json`
4. Place the file in: `android/app/google-services.json`

## Step 3: Add iOS App

1. In Firebase Console, click the iOS icon
2. Register your iOS app:
   - **Bundle ID**: Check `ios/Runner.xcodeproj` or `ios/Runner/Info.plist`
   - **App nickname**: MRMS iOS (optional)
3. Download `GoogleService-Info.plist`
4. Place the file in: `ios/Runner/GoogleService-Info.plist`
5. Open `ios/Runner.xcworkspace` in Xcode
6. Right-click on `Runner` folder → "Add Files to Runner"
7. Select `GoogleService-Info.plist` and ensure "Copy items if needed" is checked

## Step 4: Enable Firebase Services

### Authentication
1. Go to **Authentication** → **Get Started**
2. Enable **Email/Password** sign-in method
3. Click "Save"

### Cloud Firestore
1. Go to **Firestore Database** → **Create database**
2. Start in **test mode** (for development)
3. Choose a location (select closest to Uganda if available, or default)
4. Click "Enable"

### Storage (Optional - for images and documents)
1. Go to **Storage** → **Get Started**
2. Start in **test mode**
3. Choose a location
4. Click "Done"
5. Replace default rules with the **Firebase Storage rules** below (in Storage → Rules).

## Step 5: Configure Firestore Security Rules

For development, you can use these basic rules. **Update them for production!**

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Users can read/write their own data
    match /users/{userId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
    
    // Properties - landlords can manage their own properties
    match /properties/{propertyId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && 
        resource.data.landlordId == request.auth.uid;
    }
    
    // Tenants - read/write based on ownership
    match /tenants/{tenantId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null;
    }
    
    // Payments - read/write based on tenant/landlord relationship
    match /payments/{paymentId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null;
    }
    
    // Maintenance requests
    match /maintenance/{maintenanceId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null;
    }
    
    // Documents
    match /documents/{documentId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null;
    }
  }
}
```

## Step 5b: Configure Firebase Storage Rules

If you use Storage for profile images, property logos, caretaker IDs, or user documents, set these rules to fix permission errors. In **Firebase Console** go to **Storage** → **Rules**, paste the rules below, and click **Publish**.

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    // Authenticated users can read/write (app uses auth for all uploads)
    match /{allPaths=**} {
      allow read, write: if request.auth != null;
    }
  }
}
```

Paths used by the app:
- `profile_images/{userId}-{timestamp}.jpg` — profile photos
- `property_logos/{id}-{timestamp}.jpg` — property logos
- `caretaker_ids/{landlordId}-{timestamp}.jpg` — caretaker ID images
- `user_documents/{userId}/{type}-{timestamp}.jpg` — user documents (IDs, certificates, etc.)

## Step 6: Update Android Configuration

1. Open `android/build.gradle.kts`
2. Add the Google Services plugin to the dependencies:
   ```kotlin
   dependencies {
       classpath("com.google.gms:google-services:4.4.0")
   }
   ```

3. Open `android/app/build.gradle.kts`
4. Add at the bottom:
   ```kotlin
   apply(plugin = "com.google.gms.google-services")
   ```

## Step 7: Update iOS Configuration

1. Open `ios/Podfile`
2. Ensure you have the Firebase pods (they should be added automatically)
3. Run:
   ```bash
   cd ios
   pod install
   cd ..
   ```

## Step 8: Test Firebase Connection

1. Run the app:
   ```bash
   flutter run
   ```

2. Try to register a new user
3. Check Firebase Console → Authentication to see if the user was created
4. Check Firestore Database to see if user data was saved

## Troubleshooting

### Android Issues
- **Error: "Default FirebaseApp is not initialized"**
  - Ensure `google-services.json` is in `android/app/`
  - Rebuild the app: `flutter clean && flutter pub get && flutter run`

### iOS Issues
- **Error: "Could not find GoogleService-Info.plist"**
  - Ensure the file is in `ios/Runner/`
  - Check Xcode project to ensure it's included in the target

### General Issues
- **Firebase not initializing**
  - Check that `firebase_core` is in `pubspec.yaml`
  - Ensure you've run `flutter pub get`
  - Check console for specific error messages

## Production Considerations

Before deploying to production:

1. **Update Firestore Security Rules** - Implement proper authentication and authorization
2. **Enable App Check** - Protect your backend resources from abuse
3. **Set up proper indexes** - Deploy the indexes in `firestore.indexes.json` (see **Required Firestore indexes** below)
4. **Configure Storage Rules** - For file uploads
5. **Enable Analytics** - Track app usage
6. **Set up Crashlytics** - Monitor app crashes
7. **Configure Remote Config** - For feature flags

## Required Firestore indexes

The app uses composite queries that need indexes. Use either method:

**Option A – Deploy from project (recommended)**  
From the project root:

```bash
firebase deploy --only firestore:indexes
```

(Requires Firebase CLI and `firebase init` with Firestore.)

**Option B – Create in Firebase Console**  
Go to **Firestore Database** → **Indexes** and create each composite index below. You can also click the link in the error message when a query fails; it opens the console with the index pre-filled.

| Collection            | Fields (order) |
|-----------------------|-----------------|
| **user_documents**    | `userId` (Ascending), `uploadedAt` (Descending) |
| **caretakers**        | `landlordId` (Ascending), `createdAt` (Descending) |
| **tenants**           | `landlordId` (Ascending), `status` (Ascending) |
| **tenants**           | `landlordId` (Ascending), `createdAt` (Descending) |
| **tenants**           | `propertyId` (Ascending), `status` (Ascending) |
| **tenants**           | `tenantEmail` (Ascending), `status` (Ascending) |
| **maintenance**       | `landlordId` (Ascending), `reportedDate` (Descending) |
| **maintenance**       | `propertyId` (Ascending), `reportedDate` (Descending) |
| **maintenance**       | `tenantId` (Ascending), `reportedDate` (Descending) |
| **maintenance**       | `propertyId` (Ascending), `status` (Ascending), `reportedDate` (Descending) |
| **maintenance_messages** | `requestId` (Ascending), `createdAt` (Ascending) |
| **maintenance_messages** | `propertyId` (Ascending), `type` (Ascending), `createdAt` (Descending) |
| **properties**        | `landlordId` (Ascending), `createdAt` (Descending) |
| **payments**          | `tenantId` (Ascending), `dueDate` (Descending) |
| **payments**          | `propertyId` (Ascending), `dueDate` (Descending) |
| **payments**          | `propertyId` (Ascending), `dueDate` (Ascending) — for date range |
| **payments**          | `status` (Ascending), `dueDate` (Ascending) |
| **payments**          | `status` (Ascending), `periodEnd` (Ascending) |
| **rooms**             | `propertyId` (Ascending), `name` (Ascending) |
| **rooms**             | `propertyId` (Ascending), `status` (Ascending), `name` (Ascending) |
| **documents**         | `propertyId` (Ascending), `issueDate` (Descending) |
| **documents**         | `tenantId` (Ascending), `issueDate` (Descending) |
| **notifications**     | `userId` (Ascending), `createdAt` (Descending) |

The full definitions are in **`firestore.indexes.json`** in the project root.

## Deploying Firestore automatically

You can deploy Firestore **rules** and **indexes** from your machine or from CI.

### One-time setup

1. **Install Firebase CLI** (if not already):
   ```bash
   npm install -g firebase-tools
   ```
   Or with Dart: `dart pub global activate flutterfire_cli` does not install Firebase CLI; use npm/Node or a standalone installer from [Firebase CLI](https://firebase.google.com/docs/cli).

2. **Log in and select project**:
   ```bash
   firebase login
   firebase use mrms-b7aa6
   ```
   Use your project ID if different (see `firebase.json` or Firebase Console).

### Deploy from your machine

From the **project root** (`MRMS/`):

```bash
firebase deploy --only firestore
```

This deploys both `firestore.rules` and `firestore.indexes.json`.

- **Indexes only:** `firebase deploy --only firestore:indexes`
- **Rules only:** `firebase deploy --only firestore:rules`

### Deploy script (one command)

A script is in the repo so you can run:

- **Windows (PowerShell):** `.\scripts\deploy-firestore.ps1`
- **macOS/Linux:** `./scripts/deploy-firestore.sh`

### Automatic deploy on git push (CI/CD)

To deploy automatically when you push to `main` (e.g. with GitHub Actions):

1. **Generate a CI token** (one-time, on your machine):
   ```bash
   firebase login:ci
   ```
   Copy the long token it prints.

2. **Add the token as a secret** in your Git host:
   - **GitHub:** Repo → **Settings** → **Secrets and variables** → **Actions** → **New repository secret**
   - Name: `FIREBASE_TOKEN`
   - Value: the token from step 1

3. The workflow in **`.github/workflows/deploy-firestore.yml`** runs on every push to `main` that changes `firestore.rules` or `firestore.indexes.json`, and runs `firebase deploy --only firestore`.

You do not need to run `firebase deploy` manually for Firestore when using this workflow.

## Additional Resources

- [FlutterFire Documentation](https://firebase.flutter.dev/)
- [Firebase Console](https://console.firebase.google.com/)
- [Firestore Documentation](https://firebase.google.com/docs/firestore)
- [Firebase Authentication](https://firebase.google.com/docs/auth)

## Support

If you encounter issues:
1. Check Firebase Console for error logs
2. Review Flutter console output
3. Check Firebase status page
4. Consult Firebase documentation

---

**Note**: Keep your `google-services.json` and `GoogleService-Info.plist` files secure and never commit them to public repositories if they contain sensitive information.









