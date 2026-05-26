import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

/// Service for handling Mobile Money integrations.
///
/// This implementation focuses on **MTN MoMo Collections (sandbox)** first.
/// You need to create a MoMo developer account and fill in your sandbox
/// credentials below before this will work end‑to‑end.
class MobileMoneyService {
  // MTN MoMo (Collections) base URL – using sandbox for now.
  static const String _mtnBaseUrl = 'https://sandbox.momodeveloper.mtn.com';

  // TODO: Replace the placeholders with your real sandbox credentials.
  // Obtain these from the MoMo Developer portal after creating an API user.
  //
  // - _mtnCollectionSubscriptionKey: "Primary key" for Collections product
  // - _mtnApiUserId: API User UUID you created (X-Reference-Id when creating user)
  // - _mtnApiKey: API Key generated for that API User
  static const String _mtnCollectionSubscriptionKey =
      'YOUR_MTN_COLLECTION_SUBSCRIPTION_KEY';
  static const String _mtnApiUserId = 'YOUR_MTN_API_USER_ID';
  static const String _mtnApiKey = 'YOUR_MTN_API_KEY';

  // Target environment – keep as "sandbox" while testing.
  static const String _mtnTargetEnvironment = 'sandbox';

  final Uuid _uuid = const Uuid();

  /// Get an access token for MTN Collections.
  ///
  /// Uses the API User ID and API Key to obtain a bearer token.
  Future<String> _getMtnAccessToken() async {
    final url = Uri.parse('$_mtnBaseUrl/collection/token/');

    // Basic auth: base64(apiUserId:apiKey)
    final basicAuth = base64Encode(utf8.encode('$_mtnApiUserId:$_mtnApiKey'));

    final response = await http.post(
      url,
      headers: {
        'Authorization': 'Basic $basicAuth',
        'Ocp-Apim-Subscription-Key': _mtnCollectionSubscriptionKey,
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final token = data['access_token'] as String?;
      if (token == null || token.isEmpty) {
        throw 'MTN token response missing access_token';
      }
      return token;
    }

    throw 'Failed to get MTN access token: ${response.statusCode} ${response.body}';
  }

  /// Initiate an MTN MoMo **request to pay** (Collections).
  ///
  /// Returns the `referenceId` (UUID) used for the request, which you can
  /// later pass to [checkMtnPaymentStatus] to query the transaction status.
  Future<String> initiateMtnPayment({
    required String phoneNumber,
    required double amount,
    required String reference,
    String? description,
  }) async {
    final token = await _getMtnAccessToken();
    final requestUrl =
        Uri.parse('$_mtnBaseUrl/collection/v1_0/requesttopay');

    // MTN requires a UUID per request as X-Reference-Id.
    final referenceId = _uuid.v4();

    final body = jsonEncode({
      'amount': amount.toStringAsFixed(0),
      'currency': 'UGX',
      'externalId': reference,
      'payer': {
        'partyIdType': 'MSISDN',
        'partyId': phoneNumber,
      },
      'payerMessage': description ?? 'Rent Payment',
      'payeeNote': 'MRMS Rent Payment',
    });

    final response = await http.post(
      requestUrl,
      headers: {
        'Authorization': 'Bearer $token',
        'X-Reference-Id': referenceId,
        'X-Target-Environment': _mtnTargetEnvironment,
        'Ocp-Apim-Subscription-Key': _mtnCollectionSubscriptionKey,
        'Content-Type': 'application/json',
      },
      body: body,
    );

    // MTN returns 202 (Accepted) for a valid requesttopay.
    if (response.statusCode == 202) {
      return referenceId;
    }

    throw 'MTN requesttopay failed: ${response.statusCode} ${response.body}';
  }

  /// Check the status of a previously initiated MTN request to pay.
  ///
  /// `referenceId` is the value returned by [initiateMtnPayment].
  Future<Map<String, dynamic>> checkMtnPaymentStatus({
    required String referenceId,
  }) async {
    final token = await _getMtnAccessToken();
    final url = Uri.parse(
        '$_mtnBaseUrl/collection/v1_0/requesttopay/$referenceId');

    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Bearer $token',
        'X-Target-Environment': _mtnTargetEnvironment,
        'Ocp-Apim-Subscription-Key': _mtnCollectionSubscriptionKey,
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }

    throw 'Failed to check MTN payment status: ${response.statusCode} ${response.body}';
  }

  /// Validate phone number format for Uganda.
  bool isValidUgandaPhoneNumber(String phoneNumber) {
    // Remove any spaces or dashes
    final cleaned = phoneNumber.replaceAll(RegExp(r'[\s-]'), '');

    // Check if it starts with +256 or 256 or 0
    if (cleaned.startsWith('+256')) {
      return cleaned.length == 13; // +256700000000
    } else if (cleaned.startsWith('256')) {
      return cleaned.length == 12; // 256700000000
    } else if (cleaned.startsWith('0')) {
      return cleaned.length == 10; // 0700000000
    }

    return false;
  }

  /// Format phone number to standard MTN MSISDN format (e.g. 256700000000).
  String formatPhoneNumberForMtn(String phoneNumber) {
    final cleaned = phoneNumber.replaceAll(RegExp(r'[\s-+]'), '');

    if (cleaned.startsWith('256')) {
      return cleaned;
    } else if (cleaned.startsWith('0') && cleaned.length == 10) {
      // 0700... -> 256700...
      return '256${cleaned.substring(1)}';
    }

    return cleaned;
  }

  /// Detect mobile money provider from phone number (very simplified).
  ///
  /// For now, we only **support MTN** in the app flow, so this is mainly
  /// used to warn when the number is unlikely to be MTN.
  String detectProvider(String phoneNumber) {
    final normalized = formatPhoneNumberForMtn(phoneNumber);

    // Basic heuristic: MTN Uganda numbers are typically 25677/25678/25639 etc.
    if (normalized.startsWith('25677') ||
        normalized.startsWith('25678') ||
        normalized.startsWith('25639')) {
      return 'mtn';
    }

    // Treat everything else as "other" for now.
    return 'other';
  }
}









