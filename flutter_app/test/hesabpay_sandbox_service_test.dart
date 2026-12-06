import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:qamvio_pos/features/payments/sandbox/hesabpay_sandbox_service.dart';

void main() {
  const now = '2026-12-06T15:00:00.000Z';
  final fixedNow = DateTime.parse(now);

  Map<String, dynamic> validResponse({
    String url = 'https://checkout-sandbox.hesab.com/pay?id=test',
    int amountMinor = 12500,
    String expiry = '2026-12-06T16:00:00.000Z',
  }) => {
        'testOnly': true,
        'status': 'session_created',
        'sessionId': 'sandbox-session-12345',
        'orderReference': 'QAMVIO-order-123',
        'checkoutUrl': url,
        'amountMinor': amountMinor,
        'expiresAt': expiry,
      };

  group('HesabPaySandboxService', () {
    test('parses a valid sandbox checkout response', () {
      final checkout = HesabPaySandboxService.parseCheckoutResponse(
        validResponse(),
        expectedAmountMinor: 12500,
        now: fixedNow,
      );
      expect(checkout.checkoutUrl.host, 'checkout-sandbox.hesab.com');
      expect(checkout.sessionId, 'sandbox-session-12345');
      expect(checkout.orderReference, 'QAMVIO-order-123');
      expect(checkout.amountMinor, 12500);
      expect(checkout.expiresAt, DateTime.parse('2026-12-06T16:00:00.000Z'));
    });

    test('rejects a malformed response', () {
      expect(
        () => HesabPaySandboxService.parseCheckoutResponse(
          'not-an-object',
          expectedAmountMinor: 12500,
          now: fixedNow,
        ),
        throwsFormatException,
      );
      expect(
        () => HesabPaySandboxService.parseCheckoutResponse(
          {'testOnly': true},
          expectedAmountMinor: 12500,
          now: fixedNow,
        ),
        throwsFormatException,
      );
    });

    test('rejects a response amount that differs from the requested amount', () {
      expect(
        () => HesabPaySandboxService.parseCheckoutResponse(
          validResponse(amountMinor: 12501),
          expectedAmountMinor: 12500,
          now: fixedNow,
        ),
        throwsFormatException,
      );
    });

    test('rejects expired checkout sessions', () {
      expect(
        () => HesabPaySandboxService.parseCheckoutResponse(
          validResponse(expiry: '2026-12-06T14:59:59.000Z'),
          expectedAmountMinor: 12500,
          now: fixedNow,
        ),
        throwsFormatException,
      );
    });

    test('accepts only HTTPS HesabPay checkout hosts', () {
      for (final url in [
        'http://checkout-sandbox.hesab.com/pay',
        'https://evil.example/pay',
        'https://hesab.com.evil.example/pay',
        'https://user@checkout-sandbox.hesab.com/pay',
        'javascript:alert(1)',
      ]) {
        expect(
          () => HesabPaySandboxService.parseCheckoutResponse(
            validResponse(url: url),
            expectedAmountMinor: 12500,
            now: fixedNow,
          ),
          throwsFormatException,
          reason: 'Should reject $url',
        );
      }
    });

    test('rejects an invalid requested amount', () {
      expect(
        () => HesabPaySandboxService.parseCheckoutResponse(
          validResponse(),
          expectedAmountMinor: 0,
          now: fixedNow,
        ),
        throwsArgumentError,
      );
      expect(
        () => HesabPaySandboxService.parseCheckoutResponse(
          validResponse(),
          expectedAmountMinor: 100000000,
          now: fixedNow,
        ),
        throwsArgumentError,
      );
    });

    test('requires an authenticated Supabase session before invoking function', () async {
      final client = SupabaseClient(
        'https://example.supabase.co',
        'public-anon-key-for-unit-test',
      );
      addTearDown(client.dispose);
      final service = HesabPaySandboxService(client: client);
      await expectLater(
        service.createAfnCheckout(
          amountMinor: 12500,
          idempotencyKey: 'qamvio-test-idempotency-0001',
        ),
        throwsStateError,
      );
    });

    test('rejects invalid amount before making an authenticated request', () async {
      final client = SupabaseClient(
        'https://example.supabase.co',
        'public-anon-key-for-unit-test',
      );
      addTearDown(client.dispose);
      final service = HesabPaySandboxService(client: client);
      await expectLater(
        service.createAfnCheckout(
          amountMinor: 0,
          idempotencyKey: 'qamvio-test-idempotency-0001',
        ),
        throwsArgumentError,
      );
    });
  });
}
