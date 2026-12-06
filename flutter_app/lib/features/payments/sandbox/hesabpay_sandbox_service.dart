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

  static const int maximumAmountMinor = 99999999;

  static HesabPaySandboxCheckout parseCheckoutResponse(
    Object? response, {
    required int expectedAmountMinor,
    DateTime? now,
  }) {
    if (expectedAmountMinor <= 0 || expectedAmountMinor > maximumAmountMinor) {
      throw ArgumentError.value(expectedAmountMinor, 'expectedAmountMinor');
    }
    if (response is! Map) {
      throw const FormatException('HesabPay returned an unexpected sandbox response.');
    }
    final data = Map<String, dynamic>.from(response);
    if (data['testOnly'] != true ||
        data['status'] != 'session_created' ||
        data['sessionId'] is! String ||
        (data['sessionId'] as String).trim().isEmpty ||
        data['orderReference'] is! String ||
        (data['orderReference'] as String).trim().isEmpty ||
        data['checkoutUrl'] is! String ||
        data['amountMinor'] is! num ||
        (data['amountMinor'] as num).toInt() != expectedAmountMinor ||
        data['expiresAt'] is! String) {
      throw const FormatException('HesabPay returned an unexpected sandbox response.');
    }

    final uri = Uri.tryParse(data['checkoutUrl'] as String);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        !(uri.host == 'hesab.com' || uri.host.endsWith('.hesab.com'))) {
      throw const FormatException('HesabPay returned an untrusted checkout URL.');
    }
    final expiry = DateTime.tryParse(data['expiresAt'] as String);
    if (expiry == null || !expiry.isAfter(now ?? DateTime.now())) {
      throw const FormatException('HesabPay checkout session has expired.');
    }
    return HesabPaySandboxCheckout(
      checkoutUrl: uri,
      sessionId: data['sessionId'] as String,
      orderReference: data['orderReference'] as String,
      amountMinor: expectedAmountMinor,
      expiresAt: expiry,
    );
  }

  Future<HesabPaySandboxCheckout> createAfnCheckout({
    required int amountMinor,
    required String idempotencyKey,
  }) async {
    if (amountMinor <= 0 || amountMinor > maximumAmountMinor) {
      throw ArgumentError.value(amountMinor, 'amountMinor',
          'AFN amount is outside the HesabPay sandbox limit.');
    }
    if (idempotencyKey.trim().length < 16 || idempotencyKey.trim().length > 128) {
      throw ArgumentError.value(idempotencyKey, 'idempotencyKey',
          'Idempotency key must contain 16 to 128 characters.');
    }
    if (_client.auth.currentSession == null) {
      throw StateError('Sign in to your QAMVIO cloud account first.');
    }

    final response = await _client.functions.invoke(
      'qamvio-hesabpay-sandbox',
      body: {'amountMinor': amountMinor},
      headers: {'Idempotency-Key': idempotencyKey.trim()},
    );
    if (response.status < 200 || response.status >= 300) {
      final data = response.data;
      final errorCode = data is Map ? data['error'] : null;
      throw StateError('HesabPay sandbox request failed (' +
          (errorCode?.toString() ?? 'HTTP ' + response.status.toString()) + ').');
    }
    return parseCheckoutResponse(
      response.data,
      expectedAmountMinor: amountMinor,
    );
  }
}
