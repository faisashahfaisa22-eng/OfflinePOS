import 'package:flutter_test/flutter_test.dart';
import 'package:qamvio_pos/features/payments/sandbox/mock_payment_service.dart';

void main() {
  group('MockPaymentService — TEST ONLY / NO REAL MONEY', () {
    late MockPaymentService service;

    setUp(() {
      service = MockPaymentService(maxAmountMinor: 50000);
    });

    test('creates synthetic test transaction', () {
      final tx = service.create(
        amountMinor: 1200,
        currency: 'AFN',
        idempotencyKey: 'test-order-001',
      );

      expect(tx.isTest, isTrue);
      expect(tx.id, startsWith('QAMVIO-TEST-'));
      expect(tx.status, MockPaymentStatus.awaitingConfirmation);
      expect(MockPaymentService.safetyLabel, 'TEST — NO REAL MONEY');
    });

    test('same idempotency key returns same transaction', () {
      final first = service.create(
        amountMinor: 1200,
        currency: 'AFN',
        idempotencyKey: 'duplicate-key',
      );
      final second = service.create(
        amountMinor: 1200,
        currency: 'AFN',
        idempotencyKey: 'duplicate-key',
      );

      expect(second.id, first.id);
      expect(service.transactions, hasLength(1));
    });

    test('rejects reuse of key with different amount', () {
      service.create(
        amountMinor: 1200,
        currency: 'AFN',
        idempotencyKey: 'conflicting-key',
      );

      expect(
        () => service.create(
          amountMinor: 1300,
          currency: 'AFN',
          idempotencyKey: 'conflicting-key',
        ),
        throwsStateError,
      );
    });

    test('rejects invalid amounts and unsupported currencies', () {
      expect(
        () => service.create(
          amountMinor: 0,
          currency: 'AFN',
          idempotencyKey: 'zero',
        ),
        throwsArgumentError,
      );
      expect(
        () => service.create(
          amountMinor: 60000,
          currency: 'AFN',
          idempotencyKey: 'over-limit',
        ),
        throwsArgumentError,
      );
      expect(
        () => service.create(
          amountMinor: 100,
          currency: 'EUR',
          idempotencyKey: 'unsupported-currency',
        ),
        throwsArgumentError,
      );
    });

    test('rejects skipping transaction states', () {
      service.create(
        amountMinor: 100,
        currency: 'AFN',
        idempotencyKey: 'state-test',
      );

      expect(
        () => service.transition('state-test', MockPaymentStatus.succeeded),
        throwsStateError,
      );
    });

    test('allows a complete synthetic success path', () {
      service.create(
        amountMinor: 100,
        currency: 'USD',
        idempotencyKey: 'success-path',
      );
      service.transition('success-path', MockPaymentStatus.submitted);
      service.transition('success-path', MockPaymentStatus.pending);
      final result = service.transition(
        'success-path',
        MockPaymentStatus.succeeded,
      );

      expect(result.status, MockPaymentStatus.succeeded);
      expect(result.isTest, isTrue);
    });

    test('emergency freeze blocks creation and progression', () {
      service.create(
        amountMinor: 100,
        currency: 'AFN',
        idempotencyKey: 'freeze-test',
      );
      service.setEmergencyFreeze(true);

      expect(
        () => service.create(
          amountMinor: 100,
          currency: 'AFN',
          idempotencyKey: 'blocked-create',
        ),
        throwsStateError,
      );
      expect(
        () => service.transition('freeze-test', MockPaymentStatus.submitted),
        throwsStateError,
      );
      expect(service.isFrozen, isTrue);
    });
  });
}
