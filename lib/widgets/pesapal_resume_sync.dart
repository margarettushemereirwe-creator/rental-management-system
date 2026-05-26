import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/pesapal_functions_service.dart';
import '../utils/constants.dart';

/// On app resume, syncs any in-flight PesaPal payment so Firestore updates
/// even if the tenant returns before the IPN listener runs.
class PesaPalResumeSync extends StatefulWidget {
  const PesaPalResumeSync({super.key, required this.child});

  final Widget child;

  @override
  State<PesaPalResumeSync> createState() => _PesaPalResumeSyncState();
}

class _PesaPalResumeSyncState extends State<PesaPalResumeSync>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncIfNeeded());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncIfNeeded();
    }
  }

  Future<void> _syncIfNeeded() async {
    final prefs = await SharedPreferences.getInstance();
    final paymentId = prefs.getString(PesaPalPrefsKeys.pendingPaymentId);
    if (paymentId == null || paymentId.isEmpty) return;

    final status =
        await PesaPalFunctionsService().syncPaymentStatus(paymentId);
    if (!mounted) return;

    if (status == 'paid' ||
        status == 'failed' ||
        status == 'cancelled') {
      await prefs.remove(PesaPalPrefsKeys.pendingPaymentId);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
