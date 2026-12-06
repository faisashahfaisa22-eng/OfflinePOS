import 'package:supabase_flutter/supabase_flutter.dart';

class HesabPaySandboxCheckout {
  const HesabPaySandboxCheckout({
    required this.checkoutUrl,
    required this.sessionId,
    required this.orderReference,
    required this.amountMinor,
    required this.expiresAt,
  });
  final Uri checkoutUrl;
  final String sessionId;
  final String orderReference;
  final int amountMinor;
  final DateTime expiresAt;
}

class HesabPaySandboxService {
  HesabPaySandboxService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;
  final SupabaseClient _client;

  Future<HesabPaySandboxCheckout> createAfnCheckout({
    required int amountMinor,
    required String idempotencyKey,
  }) async {
    if (_client.auth.currentSession == null) {
      throw StateError('Sign in to your QAMVIO cloud account first.');
    }
    if (amountMinor <= 0 || amountMinor > 99999999) {
      throw ArgumentError.value(amountMinor, 'amountMinor', 'AFN amount is outside the HesabPay sandbox limit.');
    }
    final response = await _client.functions.invoke(
      'qamvio-hesabpay-sandbox',
      body: {'amountMinor': amountMinor},
      headers: {'Idempotency-Key': idempotencyKey},
    );
    if (response.status < 200 || response.status >= 300) {
      final data = response.data;
      final errorCode = data is Map ? data['error'] : null;
      throw StateError('HesabPay sandbox request failed (' +
          (errorCode?.toString() ?? 'HTTP ' + response.status.toString()) + ').');
    }
    final data = Map<String, dynamic>.from(response.data as Map);
    if (data['testOnly'] != true || data['status'] != 'session_created' ||
        data['sessionId'] is! String || data['orderReference'] is! String ||
        data['checkoutUrl'] is! String || data['amountMinor'] is! num ||
        data['expiresAt'] is! String) {
      throw StateError('HesabPay returned an unexpected sandbox response.');
    }
    final uri = Uri.tryParse(data['checkoutUrl'] as String);
    if (uri == null || uri.scheme != 'https' ||
        !(uri.host == 'hesab.com' || uri.host.endsWith('.hesab.com'))) {
      throw StateError('HesabPay returned an untrusted checkout URL.');
    }
    final expiry = DateTime.tryParse(data['expiresAt'] as String);
    if (expiry == null || !expiry.isAfter(DateTime.now())) {
      throw StateError('HesabPay checkout session has expired.');
    }
    return HesabPaySandboxCheckout(
      checkoutUrl: uri,
      sessionId: data['sessionId'] as String,
      orderReference: data['orderReference'] as String,
      amountMinor: (data['amountMinor'] as num).toInt(),
      expiresAt: expiry,
    );
  }
}
