import 'package:flutter_test/flutter_test.dart';
import 'package:qamvio_pos/features/payments/sandbox/mock_payment_service.dart';

void main() {
  group('QAMVIO USDT mock exchange', () {
    test('creates a USDT test request without moving real funds', () {
      final service = MockPaymentService();
      final tx = service.create(
        amountMinor: 2500,
        currency: 'USDT',
        idempotencyKey: 'qamvio-usdt-test-0001',
      );

      expect(tx.currency, 'USDT');
      expect(tx.amountMinor, 2500);
      expect(tx.isTest, isTrue);
      expect(tx.id, startsWith('QAMVIO-TEST-'));
      expect(tx.status, MockPaymentStatus.awaitingConfirmation);
    });

    test('reuses an identical idempotency key and rejects changed details', () {
      final service = MockPaymentService();
      const key = 'qamvio-usdt-test-0002';
      final first = service.create(
        amountMinor: 1000,
        currency: 'USDT',
        idempotencyKey: key,
      );
      final same = service.create(
        amountMinor: 1000,
        currency: 'USDT',
        idempotencyKey: key,
      );
      expect(same.id, first.id);
      expect(
        () => service.create(
          amountMinor: 2000,
          currency: 'USDT',
          idempotencyKey: key,
        ),
        throwsStateError,
      );
    });

    test('emergency freeze blocks USDT test requests', () {
      final service = MockPaymentService()..setEmergencyFreeze(true);
      expect(
        () => service.create(
          amountMinor: 100,
          currency: 'USDT',
          idempotencyKey: 'qamvio-usdt-test-0003',
        ),
        throwsStateError,
      );
    });
  });
}
