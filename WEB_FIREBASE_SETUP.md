# Firebase Web Setup Guide

## Problem
The app shows a blank page on web because Firebase is not configured for the web platform.

## Solution: Use FlutterFire CLI (Recommended)

The easiest way to configure Firebase for all platforms (Android, iOS, Web) is using FlutterFire CLI.

### Step 1: Install FlutterFire CLI

```powershell
dart pub global activate flutterfire_cli
```

### Step 2: Login to Firebase

```powershell
firebase login
```

### Step 3: Configure Firebase for your project

```powershell
flutterfire configure
```

This command will:
- Detect your Firebase projects
- Let you select which project to use
- Detect your Flutter apps (Android, iOS, Web)
- Generate `lib/firebase_options.dart` with all configurations
- Automatically configure your apps

### Step 4: Update main.dart

The `main.dart` file will automatically use the generated `firebase_options.dart` file.

### Step 5: Run the app

```powershell
flutter run -d chrome
```

## Alternative: Manual Web Configuration

If you prefer to configure Firebase manually for web:

### Step 1: Add Web App in Firebase Console

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select your project
3. Click the **Web icon** (`</>`) or "Add app" → Web
4. Register your web app:
   - **App nickname**: MRMS Web (optional)
   - **Firebase Hosting**: Not needed for now (optional)
5. Copy the Firebase configuration object

### Step 2: Update web/index.html

Add the Firebase SDK scripts and configuration to `web/index.html`:

```html
<!DOCTYPE html>
<html>
<head>
  <!-- ... existing head content ... -->
  
  <!-- Firebase SDK -->
  <script src="https://www.gstatic.com/firebasejs/10.7.1/firebase-app-compat.js"></script>
  <script src="https://www.gstatic.com/firebasejs/10.7.1/firebase-auth-compat.js"></script>
  <script src="https://www.gstatic.com/firebasejs/10.7.1/firebase-firestore-compat.js"></script>
  <script src="https://www.gstatic.com/firebasejs/10.7.1/firebase-storage-compat.js"></script>
  
  <script>
    // Your Firebase config from Firebase Console
    const firebaseConfig = {
      apiKey: "YOUR_API_KEY",
      authDomain: "YOUR_PROJECT_ID.firebaseapp.com",
      projectId: "YOUR_PROJECT_ID",
      storageBucket: "YOUR_PROJECT_ID.appspot.com",
      messagingSenderId: "YOUR_MESSAGING_SENDER_ID",
      appId: "YOUR_APP_ID"
    };
    
    // Initialize Firebase
    firebase.initializeApp(firebaseConfig);
  </script>
</head>
<body>
  <script src="flutter_bootstrap.js" async></script>
</body>
</html>
```

### Step 3: Update main.dart

Update `Firebase.initializeApp()` to work with web:

```dart
await Firebase.initializeApp(
  options: kIsWeb 
    ? const FirebaseOptions(
        apiKey: "YOUR_API_KEY",
        authDomain: "YOUR_PROJECT_ID.firebaseapp.com",
        projectId: "YOUR_PROJECT_ID",
        storageBucket: "YOUR_PROJECT_ID.appspot.com",
        messagingSenderId: "YOUR_MESSAGING_SENDER_ID",
        appId: "YOUR_APP_ID",
      )
    : null, // Mobile uses config files
);
```

## Verification

After setup, run:
```powershell
flutter run -d chrome
```

You should see the login screen instead of a blank page.

## Troubleshooting

- **Still seeing blank page**: Check browser console (F12) for JavaScript errors
- **Firebase errors**: Ensure all Firebase services (Auth, Firestore) are enabled in Firebase Console
- **CORS errors**: Make sure your Firebase project allows your domain





