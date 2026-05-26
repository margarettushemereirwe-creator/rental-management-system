import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../config/pesapal_config.dart';

/// Result of [PesaPalFunctionsService.submitOrder].
class PesapalSubmitOrderResult {
  PesapalSubmitOrderResult({
    required this.isSuccess,
    this.redirectUrl = '',
    this.message,
    this.error,
  });

  final bool isSuccess;
  final String redirectUrl;
  final String? message;
  final String? error;
}

/// Calls the `pesapalSubmitOrder` HTTPS function (submit + sync).
class PesaPalFunctionsService {
  static final Uri _submitUri = Uri.parse(pesapalSubmitOrderUrl);

  Future<String?> _idToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return user.getIdToken();
  }

  Future<PesapalSubmitOrderResult> submitOrder({
    required String paymentId,
    required String id,
    required double amount,
    required String currency,
    required String description,
    required String email,
    String? phoneNumber,
    String? firstName,
    String? lastName,
  }) async {
    final token = await _idToken();
    if (token == null) {
      return PesapalSubmitOrderResult(
        isSuccess: false,
        error: 'You must be signed in to pay with PesaPal.',
      );
    }

    final body = <String, dynamic>{
      'paymentId': paymentId,
      'id': id,
      'amount': amount,
      'currency': currency,
      'description': description,
      'email': email,
    };
    if (phoneNumber != null && phoneNumber.trim().isNotEmpty) {
      body['phoneNumber'] = phoneNumber.trim();
    }
    if (firstName != null && firstName.trim().isNotEmpty) {
      body['firstName'] = firstName.trim();
    }
    if (lastName != null && lastName.trim().isNotEmpty) {
      body['lastName'] = lastName.trim();
    }

    final resp = await http.post(
      _submitUri,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(body),
    );

    if (resp.statusCode != 200) {
      return PesapalSubmitOrderResult(
        isSuccess: false,
        error: _parseErrorBody(resp.body) ?? resp.body,
      );
    }

    Map<String, dynamic>? data;
    try {
      data = jsonDecode(resp.body) as Map<String, dynamic>?;
    } catch (_) {
      return PesapalSubmitOrderResult(
        isSuccess: false,
        error: 'Invalid response from payment server',
      );
    }
    if (data == null) {
      return PesapalSubmitOrderResult(
        isSuccess: false,
        error: 'Invalid response from payment server',
      );
    }

    final redirect = (data['redirectUrl'] ?? '').toString().trim();
    return PesapalSubmitOrderResult(
      isSuccess: true,
      redirectUrl: redirect,
    );
  }

  /// Asks the server to refresh PesaPal status into Firestore.
  /// Returns normalized status (`paid`, `failed`, `cancelled`, `pending`) or null on failure.
  Future<String?> syncPaymentStatus(String paymentId) async {
    final token = await _idToken();
    if (token == null) return null;

    final resp = await http.post(
      _submitUri,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'action': 'syncPaymentStatus',
        'paymentId': paymentId,
      }),
    );

    if (resp.statusCode != 200) return null;

    try {
      final data = jsonDecode(resp.body);
      if (data is! Map<String, dynamic>) return null;
      if (data['ok'] != true) return null;
      return data['status']?.toString();
    } catch (_) {
      return null;
    }
  }

  static String? _parseErrorBody(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] != null) {
        return decoded['error'].toString();
      }
    } catch (_) {}
    return null;
  }
}
