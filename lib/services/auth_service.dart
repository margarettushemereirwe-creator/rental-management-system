import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import 'tenant_service.dart';
import 'caretaker_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final TenantService _tenantService = TenantService();
  final CaretakerService _caretakerService = CaretakerService();

  User? get currentUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<UserModel?> getCurrentUserData() async {
    final user = currentUser;
    if (user == null) return null;

    try {
      final doc = await _firestore
          .collection('users')
          .doc(user.uid)
          .get()
          .timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw 'Connection timeout while fetching user data.';
        },
      );
      if (doc.exists) {
        return UserModel.fromMap(doc.data()!, doc.id);
      }
      return null;
    } catch (e) {
      debugPrint('Error getting user data: $e');
      return null;
    }
  }

  Future<UserModel?> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phoneNumber,
    required UserRole role,
  }) async {
    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw 'Connection timeout. Please check your internet connection and try again.';
        },
      );

      if (userCredential.user != null) {
        final userModel = UserModel(
          id: userCredential.user!.uid,
          email: email,
          fullName: fullName,
          phoneNumber: phoneNumber,
          role: role,
          createdAt: DateTime.now(),
        );

        await _firestore
            .collection('users')
            .doc(userCredential.user!.uid)
            .set(userModel.toMap())
            .timeout(
          const Duration(seconds: 30),
          onTimeout: () {
            throw 'Connection timeout while saving user data. Please try again.';
          },
        );

        return userModel;
      }
      return null;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      final errorString = e.toString();
      if (errorString.contains('Connection reset') || 
          errorString.contains('SocketException') ||
          errorString.contains('NetworkException') ||
          errorString.contains('Failed host lookup')) {
        throw 'Network error: Please check your internet connection and try again.';
      } else if (errorString.contains('timeout') || errorString.contains('TimeoutException')) {
        throw 'Connection timeout: Please check your internet connection and try again.';
      } else if (errorString.contains('Connection refused') || errorString.contains('Unable to resolve host')) {
        throw 'Unable to connect to server. Please check your internet connection.';
      }
      throw 'An error occurred during registration. Please try again.';
    }
  }

  /// Sign in, or if no account exists try to activate a tenant/caretaker (create account from landlord-assigned email/password).
  Future<UserModel?> signInOrActivateTenant({
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim();
    final trimmedPassword = password.trim();
    try {
      return await signIn(email: trimmedEmail, password: trimmedPassword);
    } catch (e) {
      final msg = e.toString();
      final isNetworkError = msg.contains('Connection') ||
          msg.contains('timeout') ||
          msg.contains('Timeout') ||
          msg.contains('Network') ||
          msg.contains('SocketException') ||
          msg.contains('Failed host lookup');
      if (isNetworkError) rethrow;

      try {
        final userCredential = await _auth.createUserWithEmailAndPassword(
          email: trimmedEmail,
          password: trimmedPassword.isEmpty ? password : trimmedPassword,
        ).timeout(
          const Duration(seconds: 30),
          onTimeout: () {
            throw 'Connection timeout. Please check your internet connection and try again.';
          },
        );

        if (userCredential.user == null) return null;

        final newUid = userCredential.user!.uid;
        final emailLower = trimmedEmail.toLowerCase();
        final tenant = await _tenantService.getTenantByEmail(emailLower);
        final caretaker = tenant == null ? await _caretakerService.getCaretakerByEmail(emailLower) : null;

        String fullName;
        String phoneNumber;
        UserRole role;

        if (tenant != null) {
          fullName = tenant.additionalInfo?['fullName'] as String? ?? trimmedEmail.split('@').first;
          phoneNumber = tenant.additionalInfo?['phoneNumber'] as String? ?? '';
          role = UserRole.tenant;
        } else if (caretaker != null) {
          fullName = caretaker.fullName;
          phoneNumber = caretaker.phoneNumber;
          role = UserRole.caretaker;
        } else {
          fullName = trimmedEmail.split('@').first;
          phoneNumber = '';
          role = UserRole.tenant;
        }

        final userModel = UserModel(
          id: newUid,
          email: trimmedEmail,
          fullName: fullName,
          phoneNumber: phoneNumber,
          role: role,
          createdAt: DateTime.now(),
        );
        await _firestore.collection('users').doc(newUid).set(userModel.toMap());

        if (tenant != null) {
          await _tenantService.updateTenantUserId(tenant.id, newUid);
        } else if (caretaker != null) {
          await _caretakerService.updateCaretakerUserId(caretaker.id, newUid);
        }

        return userModel;
      } on FirebaseAuthException catch (authE) {
        throw _handleAuthException(authE);
      } catch (e) {
        final errMsg = e.toString();
        if (errMsg.contains('permission-denied') || errMsg.contains('PERMISSION_DENIED')) {
          throw 'Unable to complete sign-in. Please ensure Firestore rules allow tenant/caretaker access by email.';
        }
        if (errMsg.contains('failed-precondition') || errMsg.contains('index')) {
          throw 'Server configuration in progress. Please try again in a moment.';
        }
        rethrow;
      }
    }
  }

  Future<UserModel?> signIn({
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim();
    final trimmedPassword = password.trim();
    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: trimmedEmail,
        password: trimmedPassword.isEmpty ? password : trimmedPassword,
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw 'Connection timeout. Please check your internet connection and try again.';
        },
      );

      if (userCredential.user != null) {
        final userData = await getCurrentUserData();
        if (userData == null) {
          throw 'Your account data could not be loaded. Please try again or contact support.';
        }
        return userData;
      }
      return null;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      final errorString = e.toString();
      if (errorString.contains('Connection reset') || 
          errorString.contains('SocketException') ||
          errorString.contains('NetworkException') ||
          errorString.contains('Failed host lookup')) {
        throw 'Network error: Please check your internet connection and try again.';
      } else if (errorString.contains('timeout') || errorString.contains('TimeoutException')) {
        throw 'Connection timeout: Please check your internet connection and try again.';
      } else if (errorString.contains('Connection refused') || errorString.contains('Unable to resolve host')) {
        throw 'Unable to connect to server. Please check your internet connection.';
      }
      throw 'An error occurred during login. Please try again.';
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw 'Connection timeout. Please check your internet connection and try again.';
        },
      );
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      final errorString = e.toString();
      if (errorString.contains('Connection reset') || 
          errorString.contains('SocketException') ||
          errorString.contains('NetworkException') ||
          errorString.contains('Failed host lookup')) {
        throw 'Network error: Please check your internet connection and try again.';
      } else if (errorString.contains('timeout') || errorString.contains('TimeoutException')) {
        throw 'Connection timeout: Please check your internet connection and try again.';
      } else if (errorString.contains('Connection refused') || errorString.contains('Unable to resolve host')) {
        throw 'Unable to connect to server. Please check your internet connection.';
      }
      throw 'An error occurred while sending password reset email. Please try again.';
    }
  }

  /// Email/password accounts only. Re-authenticates with [currentPassword], then sets [newPassword].
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = currentUser;
    if (user == null) throw 'No user logged in';

    final email = user.email;
    if (email == null || email.trim().isEmpty) {
      throw 'Your account has no email address. Password change is not available.';
    }

    try {
      final credential = EmailAuthProvider.credential(
        email: email.trim(),
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw 'Connection timeout. Please check your internet connection and try again.';
        },
      );
      await user.updatePassword(newPassword).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw 'Connection timeout. Please check your internet connection and try again.';
        },
      );
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      final errorString = e.toString();
      if (errorString.contains('Connection reset') ||
          errorString.contains('SocketException') ||
          errorString.contains('NetworkException') ||
          errorString.contains('Failed host lookup')) {
        throw 'Network error: Please check your internet connection and try again.';
      } else if (errorString.contains('timeout') ||
          errorString.contains('TimeoutException')) {
        throw 'Connection timeout: Please check your internet connection and try again.';
      } else if (errorString.contains('Connection refused') ||
          errorString.contains('Unable to resolve host')) {
        throw 'Unable to connect to server. Please check your internet connection.';
      }
      rethrow;
    }
  }

  Future<void> updateUserProfile({
    String? fullName,
    String? phoneNumber,
    String? profileImageUrl,
  }) async {
    final user = currentUser;
    if (user == null) throw 'No user logged in';

    try {
      final updates = <String, dynamic>{};
      if (fullName != null) updates['fullName'] = fullName;
      if (phoneNumber != null) updates['phoneNumber'] = phoneNumber;
      if (profileImageUrl != null) updates['profileImageUrl'] = profileImageUrl;

      await _firestore.collection('users').doc(user.uid).update(updates);
    } catch (e) {
      throw 'Error updating profile: $e';
    }
  }

  String _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'weak-password':
        return 'The password provided is too weak. Please use a stronger password.';
      case 'email-already-in-use':
        return 'An account already exists for that email. Please use a different email or try logging in.';
      case 'user-not-found':
        return 'No account found for that email. Please check your email or register a new account.';
      case 'wrong-password':
        return 'Incorrect password. Please try again or use "Forgot Password" to reset it.';
      case 'invalid-credential':
        return 'Incorrect email or password. If this is your first login, use the exact email and starter password from your landlord.';
      case 'invalid-email':
        return 'The email address is invalid. Please enter a valid email address.';
      case 'user-disabled':
        return 'This account has been disabled. Please contact support for assistance.';
      case 'too-many-requests':
        return 'Too many failed attempts. Please wait a few minutes and try again.';
      case 'network-request-failed':
        return 'Network error: Please check your internet connection and try again.';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled. Please contact support.';
      default:
        // Check if the error message contains connection-related issues
        final message = e.message ?? '';
        if (message.contains('Connection reset') || 
            message.contains('SocketException') ||
            message.contains('NetworkException')) {
          return 'Network error: Please check your internet connection and try again.';
        }
        return 'An authentication error occurred. Please try again.';
    }
  }
}







