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
        idempotencyKey: 'test-order-000001',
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
        idempotencyKey: 'duplicate-key-0001',
      );
      final second = service.create(
        amountMinor: 1200,
        currency: 'AFN',
        idempotencyKey: 'duplicate-key-0001',
      );

      expect(second.id, first.id);
      expect(service.transactions, hasLength(1));
    });

    test('rejects reuse of key with different amount', () {
      service.create(
        amountMinor: 1200,
        currency: 'AFN',
        idempotencyKey: 'conflicting-key-01',
      );

      expect(
        () => service.create(
          amountMinor: 1300,
          currency: 'AFN',
          idempotencyKey: 'conflicting-key-01',
        ),
        throwsStateError,
      );
    });

    test('rejects idempotency keys outside the backend contract', () {
      expect(
        () => service.create(
          amountMinor: 100,
          currency: 'AFN',
          idempotencyKey: 'too-short',
        ),
        throwsArgumentError,
      );
      expect(
        () => service.create(
          amountMinor: 100,
          currency: 'AFN',
          idempotencyKey: List.filled(129, 'x').join(),
        ),
        throwsArgumentError,
      );
    });

    test('rejects invalid amounts and unsupported currencies', () {
      expect(
        () => service.create(
          amountMinor: 0,
          currency: 'AFN',
          idempotencyKey: 'zero-amount-key01',
        ),
        throwsArgumentError,
      );
      expect(
        () => service.create(
          amountMinor: 60000,
          currency: 'AFN',
          idempotencyKey: 'over-limit-key001',
        ),
        throwsArgumentError,
      );
      expect(
        () => service.create(
          amountMinor: 100,
          currency: 'EUR',
          idempotencyKey: 'unsupported-key001',
        ),
        throwsArgumentError,
      );
    });

    test('rejects skipping transaction states', () {
      service.create(
        amountMinor: 100,
        currency: 'AFN',
        idempotencyKey: 'state-test-key001',
      );

      expect(
        () => service.transition('state-test-key001', MockPaymentStatus.succeeded),
        throwsStateError,
      );
    });

    test('allows a complete synthetic success path', () {
      service.create(
        amountMinor: 100,
        currency: 'USD',
        idempotencyKey: 'success-path-key01',
      );
      service.transition('success-path-key01', MockPaymentStatus.submitted);
      service.transition('success-path-key01', MockPaymentStatus.pending);
      final result = service.transition(
        'success-path-key01',
        MockPaymentStatus.succeeded,
      );

      expect(result.status, MockPaymentStatus.succeeded);
      expect(result.isTest, isTrue);
    });

    test('emergency freeze blocks creation and progression', () {
      service.create(
        amountMinor: 100,
        currency: 'AFN',
        idempotencyKey: 'freeze-test-key001',
      );
      service.setEmergencyFreeze(true);

      expect(
        () => service.create(
          amountMinor: 100,
          currency: 'AFN',
          idempotencyKey: 'blocked-create-key01',
        ),
        throwsStateError,
      );
      expect(
        () => service.transition('freeze-test-key001', MockPaymentStatus.submitted),
        throwsStateError,
      );
      expect(service.isFrozen, isTrue);
    });
  });
}
