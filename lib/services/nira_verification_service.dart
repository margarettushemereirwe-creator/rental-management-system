import 'dart:convert';
import 'package:http/http.dart' as http;

class NiraVerificationService {
  // Placeholder API endpoint - this would be replaced with actual NIRA API
  static const String _apiUrl = 'https://api.nira.go.ug/v1/verify';
  static const String _apiKey = 'YOUR_NIRA_API_KEY';

  /// Verify a national ID number with NIRA
  /// 
  /// [nationalId] - The national ID number to verify
  /// Returns verification status and basic information if verified
  Future<Map<String, dynamic>> verifyNationalId(String nationalId) async {
    try {
      final response = await http.post(
        Uri.parse(_apiUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'nationalId': nationalId,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {
          'verified': true,
          'status': 'valid',
          'data': data,
        };
      } else if (response.statusCode == 404) {
        return {
          'verified': false,
          'status': 'not_found',
          'message': 'National ID not found in NIRA database',
        };
      } else {
        return {
          'verified': false,
          'status': 'error',
          'message': 'Verification failed: ${response.body}',
        };
      }
    } catch (e) {
      return {
        'verified': false,
        'status': 'error',
        'message': 'Error verifying national ID: $e',
      };
    }
  }

  /// Verify phone number with SIM registration database
  /// 
  /// [phoneNumber] - The phone number to verify
  /// Returns verification status
  Future<Map<String, dynamic>> verifyPhoneNumber(String phoneNumber) async {
    try {
      // This would integrate with UCC SIM registration database
      // For now, this is a placeholder
      final response = await http.post(
        Uri.parse('https://api.ucc.go.ug/v1/verify-sim'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer YOUR_UCC_API_KEY',
        },
        body: jsonEncode({
          'phoneNumber': phoneNumber,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {
          'verified': true,
          'status': 'registered',
          'data': data,
        };
      } else {
        return {
          'verified': false,
          'status': 'not_registered',
          'message': 'Phone number not found in SIM registration database',
        };
      }
    } catch (e) {
      return {
        'verified': false,
        'status': 'error',
        'message': 'Error verifying phone number: $e',
      };
    }
  }

  /// Validate national ID format for Uganda
  bool isValidNationalIdFormat(String nationalId) {
    // Ugandan National ID format: Typically 13-14 characters, alphanumeric
    // Format: CF1234567890123 (C = Citizenship, F = First letter of surname, numbers)
    final regex = RegExp(r'^[A-Z]{2}\d{11,12}$');
    return regex.hasMatch(nationalId.toUpperCase());
  }

  /// Format national ID to standard format
  String formatNationalId(String nationalId) {
    return nationalId.trim().toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
  }
}









