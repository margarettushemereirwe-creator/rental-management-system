import 'package:flutter/foundation.dart';
import 'dart:async';
import '../models/user_model.dart';
import '../services/auth_service.dart';

class AuthProvider with ChangeNotifier {
  final AuthService _authService = AuthService();
  UserModel? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;
  Timer? _signOutDebounce;

  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _currentUser != null;

  AuthProvider() {
    _initAuth();
  }

  Future<void> _initAuth() async {
    _authService.authStateChanges.listen((user) async {
      if (user != null) {
        _signOutDebounce?.cancel();
        _signOutDebounce = null;
        final newUser = await _authService.getCurrentUserData();
        // Do not clear user on transient getCurrentUserData() failure (e.g. network).
        // Only update when we have real data; otherwise keep previous user so lists don't disappear.
        if (newUser == null) {
          return; // Keep _currentUser as-is, do not notify
        }
        final sameUser = _currentUser != null && _currentUser!.id == newUser.id;
        _currentUser = newUser;
        if (!sameUser) notifyListeners();
      } else {
        // Debounce: avoid clearing user on brief null (e.g. token refresh).
        // Only clear after a delay and only if still signed out.
        _signOutDebounce?.cancel();
        _signOutDebounce = Timer(const Duration(milliseconds: 1500), () async {
          if (_authService.currentUser == null) {
            _currentUser = null;
            notifyListeners();
          }
          _signOutDebounce = null;
        });
      }
    });
  }

  Future<bool> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phoneNumber,
    required UserRole role,
  }) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      final user = await _authService.signUp(
        email: email,
        password: password,
        fullName: fullName,
        phoneNumber: phoneNumber,
        role: role,
      );

      if (user != null) {
        _currentUser = user;
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _errorMessage = 'Registration failed';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      // Extract a clean error message
      String errorMsg = e.toString();
      // Remove "Exception: " prefix if present
      if (errorMsg.startsWith('Exception: ')) {
        errorMsg = errorMsg.substring(11);
      }
      // Remove quotes if present
      if (errorMsg.startsWith("'") && errorMsg.endsWith("'")) {
        errorMsg = errorMsg.substring(1, errorMsg.length - 1);
      }
      _errorMessage = errorMsg;
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Sign in. If no account exists and the email matches a tenant added by a landlord, creates the account (activate with starter password).
  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      final user = await _authService.signInOrActivateTenant(
        email: email,
        password: password,
      );

      if (user != null) {
        _currentUser = user;
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _errorMessage = 'Login failed';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      // Extract a clean error message
      String errorMsg = e.toString();
      // Remove "Exception: " prefix if present
      if (errorMsg.startsWith('Exception: ')) {
        errorMsg = errorMsg.substring(11);
      }
      // Remove quotes if present
      if (errorMsg.startsWith("'") && errorMsg.endsWith("'")) {
        errorMsg = errorMsg.substring(1, errorMsg.length - 1);
      }
      _errorMessage = errorMsg;
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> signOut() async {
    _signOutDebounce?.cancel();
    _signOutDebounce = null;
    await _authService.signOut();
    _currentUser = null;
    notifyListeners();
  }

  Future<void> resetPassword(String email) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      await _authService.resetPassword(email);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      String errorMsg = e.toString();
      if (errorMsg.startsWith('Exception: ')) {
        errorMsg = errorMsg.substring(11);
      }
      if (errorMsg.startsWith("'") && errorMsg.endsWith("'")) {
        errorMsg = errorMsg.substring(1, errorMsg.length - 1);
      }
      _errorMessage = errorMsg;
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      await _authService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      String errorMsg = e.toString();
      if (errorMsg.startsWith('Exception: ')) {
        errorMsg = errorMsg.substring(11);
      }
      if (errorMsg.startsWith("'") && errorMsg.endsWith("'")) {
        errorMsg = errorMsg.substring(1, errorMsg.length - 1);
      }
      _errorMessage = errorMsg;
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> updateProfile({
    String? fullName,
    String? phoneNumber,
    String? profileImageUrl,
  }) async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      await _authService.updateUserProfile(
        fullName: fullName,
        phoneNumber: phoneNumber,
        profileImageUrl: profileImageUrl,
      );

      _currentUser = await _authService.getCurrentUserData();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}







