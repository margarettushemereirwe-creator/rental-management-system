import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../utils/constants.dart';

/// Embedded WebView checkout for PesaPal (not Custom Tabs / in-app browser).
///
/// Closes when the hosted callback page loads or when the callback script
/// navigates to `mrms://payments/callback`.
class PesaPalCheckoutWebViewScreen extends StatefulWidget {
  const PesaPalCheckoutWebViewScreen({
    super.key,
    required this.checkoutUrl,
  });

  final String checkoutUrl;

  @override
  State<PesaPalCheckoutWebViewScreen> createState() =>
      _PesaPalCheckoutWebViewScreenState();
}

class _PesaPalCheckoutWebViewScreenState
    extends State<PesaPalCheckoutWebViewScreen> {
  late final WebViewController _controller;
  int _loadingProgress = 0;

  void _finishCheckout() {
    if (mounted) Navigator.of(context).pop();
  }

  static bool _shouldCloseForUrl(String url) {
    try {
      final uri = Uri.parse(url);
      if (uri.scheme == 'mrms') return true;
    } catch (_) {}
    return url.toLowerCase().contains('pesapal_callback.html');
  }

  @override
  void initState() {
    super.initState();

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {
            if (mounted) setState(() => _loadingProgress = progress);
          },
          onNavigationRequest: (NavigationRequest request) {
            if (_shouldCloseForUrl(request.url)) {
              WidgetsBinding.instance
                  .addPostFrameCallback((_) => _finishCheckout());
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onPageFinished: (String url) {
            if (_shouldCloseForUrl(url)) {
              _finishCheckout();
            }
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.checkoutUrl));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PesaPal checkout'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
          tooltip: 'Close',
        ),
      ),
      body: Stack(
        alignment: Alignment.topCenter,
        children: [
          WebViewWidget(controller: _controller),
          if (_loadingProgress < 100)
            LinearProgressIndicator(
              value: _loadingProgress == 0 ? null : _loadingProgress / 100,
            ),
        ],
      ),
    );
  }
}
