# API Setup Guide for MRMS

This guide explains how to configure the external APIs required for MRMS functionality.

## Mobile Money API Integration

### MTN Mobile Money API

1. **Register for MTN Mobile Money API**
   - Visit MTN Developer Portal
   - Create an account and register your application
   - Obtain API credentials (API Key, API Secret)

2. **Update Service File**
   - Open `lib/services/mobile_money_service.dart`
   - Replace `_mtnApiKey` with your actual API key
   - Update `_mtnApiUrl` with the correct endpoint

3. **API Endpoints** (Example - verify with MTN documentation)
   - Payment Initiation: `POST /v1/mobile-money/payment`
   - Payment Status: `GET /v1/mobile-money/payment/{transactionId}`

### Airtel Money API

1. **Register for Airtel Money API**
   - Visit Airtel Developer Portal
   - Create an account and register your application
   - Obtain API credentials

2. **Update Service File**
   - Open `lib/services/mobile_money_service.dart`
   - Replace `_airtelApiKey` with your actual API key
   - Update `_airtelApiUrl` with the correct endpoint

### Testing Mobile Money Integration

For development and testing:
- Use sandbox/test environments provided by MTN/Airtel
- Test with small amounts first
- Verify transaction callbacks and webhooks

## NIRA Verification API

### National ID Verification

1. **Contact NIRA**
   - Reach out to NIRA for API access
   - Complete required registration/approval process
   - Obtain API credentials

2. **Update Service File**
   - Open `lib/services/nira_verification_service.dart`
   - Replace `_apiKey` with your actual NIRA API key
   - Update `_apiUrl` with the correct endpoint

3. **Verification Process**
   - National ID format validation
   - API call to NIRA database
   - Response handling and status updates

### SIM Registration Verification (UCC)

1. **Contact UCC**
   - Reach out to Uganda Communications Commission
   - Request access to SIM registration database API
   - Complete registration process

2. **Update Service File**
   - Update phone number verification endpoint
   - Add UCC API credentials

## Environment Variables (Recommended)

For security, use environment variables instead of hardcoding API keys:

1. **Create `.env` file** (add to `.gitignore`):
   ```
   MTN_API_KEY=your_mtn_api_key
   MTN_API_URL=https://api.mtn.com/v1
   AIRTEL_API_KEY=your_airtel_api_key
   AIRTEL_API_URL=https://api.airtel.com/v1
   NIRA_API_KEY=your_nira_api_key
   NIRA_API_URL=https://api.nira.go.ug/v1
   ```

2. **Use `flutter_dotenv` package**:
   ```yaml
   dependencies:
     flutter_dotenv: ^5.1.0
   ```

3. **Load in `main.dart`**:
   ```dart
   import 'package:flutter_dotenv/flutter_dotenv.dart';
   
   void main() async {
     await dotenv.load(fileName: ".env");
     // ... rest of main
   }
   ```

4. **Use in services**:
   ```dart
   static const String _mtnApiKey = dotenv.env['MTN_API_KEY'] ?? '';
   ```

## API Testing

### Test Credentials

For development, use test/sandbox credentials:
- Test phone numbers provided by MTN/Airtel
- Test national IDs (if available from NIRA)
- Mock responses for offline development

### Error Handling

Implement proper error handling:
- Network errors
- API rate limiting
- Invalid credentials
- Transaction failures
- Timeout handling

## Security Best Practices

1. **Never commit API keys to version control**
   - Use `.gitignore` to exclude `.env` files
   - Use environment variables or secure storage

2. **Use HTTPS for all API calls**
   - Ensure all endpoints use SSL/TLS

3. **Implement API key rotation**
   - Regularly update API keys
   - Use separate keys for development and production

4. **Validate all inputs**
   - Phone number format validation
   - Amount validation
   - Reference number validation

5. **Implement retry logic**
   - For transient failures
   - With exponential backoff

## Production Deployment

Before going to production:

1. **Switch to production API endpoints**
2. **Use production API keys**
3. **Enable webhook callbacks** for payment confirmations
4. **Set up monitoring** for API calls
5. **Implement logging** for debugging
6. **Test thoroughly** with real transactions (small amounts)

## Support Contacts

- **MTN Developer Support**: [MTN Developer Portal](https://developers.mtn.com/)
- **Airtel Developer Support**: [Airtel Developer Portal](https://developers.airtel.com/)
- **NIRA**: Contact through official channels
- **UCC**: Contact through official channels

## Notes

- API endpoints and authentication methods may vary
- Always refer to the latest official documentation
- Some APIs may require additional approvals or certifications
- Consider implementing a fallback mechanism if APIs are unavailable

---

**Important**: Keep all API credentials secure and never expose them in client-side code. Consider implementing a backend proxy for sensitive operations.









