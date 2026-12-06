/// QAMVIO Pay mock-only sandbox.
///
/// This service is intentionally in-memory and has no network/provider code.
/// It must never be used to process real funds.
enum MockPaymentStatus {
  draft,
  awaitingConfirmation,
  submitted,
  pending,
  succeeded,
  failed,
  reversed,
  expired,
}

class MockPaymentTransaction {
  const MockPaymentTransaction({
    required this.id,
    required this.idempotencyKey,
    required this.amountMinor,
    required this.currency,
    required this.status,
    required this.createdAt,
    this.isTest = true,
  });

  final String id;
  final String idempotencyKey;
  final int amountMinor;
  final String currency;
  final MockPaymentStatus status;
  final DateTime createdAt;

  /// Always true: this model represents synthetic test data only.
  final bool isTest;

  MockPaymentTransaction withStatus(MockPaymentStatus next) {
    return MockPaymentTransaction(
      id: id,
      idempotencyKey: idempotencyKey,
      amountMinor: amountMinor,
      currency: currency,
      status: next,
      createdAt: createdAt,
      isTest: true,
    );
  }
}

class MockPaymentService {
  MockPaymentService({this.maxAmountMinor = 99999999});

  final int maxAmountMinor;
  final Map<String, MockPaymentTransaction> _byIdempotencyKey = {};
  bool _frozen = false;
  int _sequence = 0;

  bool get isFrozen => _frozen;
  static const safetyLabel = 'TEST — NO REAL MONEY';

  /// Emergency freeze prevents creation and progression of mock transactions.
  void setEmergencyFreeze(bool frozen) {
    _frozen = frozen;
  }

  /// Creates a synthetic transaction only. No HTTP or provider calls exist.
  MockPaymentTransaction create({
    required int amountMinor,
    required String currency,
    required String idempotencyKey,
  }) {
    if (_frozen) {
      throw StateError('Sandbox is frozen; new transactions are blocked.');
    }
    if (amountMinor <= 0 || amountMinor > maxAmountMinor) {
      throw ArgumentError.value(amountMinor, 'amountMinor', 'Amount is outside the mock limit.');
    }
    final normalizedCurrency = currency.trim().toUpperCase();
    if (!const {'AFN', 'USD', 'USDT'}.contains(normalizedCurrency)) {
      throw ArgumentError.value(currency, 'currency', 'Unsupported mock currency.');
    }
    final key = idempotencyKey.trim();
    if (key.length < 16 || key.length > 128) {
      throw ArgumentError.value(idempotencyKey, 'idempotencyKey', 'Idempotency key must be 16 to 128 characters.');
    }

    final existing = _byIdempotencyKey[key];
    if (existing != null) {
      if (existing.amountMinor != amountMinor ||
          existing.currency != normalizedCurrency) {
        throw StateError('Idempotency key was already used with different details.');
      }
      return existing;
    }

    _sequence += 1;
    final transaction = MockPaymentTransaction(
      id: 'QAMVIO-TEST-${_sequence.toString().padLeft(6, '0')}',
      idempotencyKey: key,
      amountMinor: amountMinor,
      currency: normalizedCurrency,
      status: MockPaymentStatus.awaitingConfirmation,
      createdAt: DateTime.now().toUtc(),
    );
    _byIdempotencyKey[key] = transaction;
    return transaction;
  }

  MockPaymentTransaction transition(
    String idempotencyKey,
    MockPaymentStatus next,
  ) {
    if (_frozen) {
      throw StateError('Sandbox is frozen; transaction progression is blocked.');
    }
    final current = _byIdempotencyKey[idempotencyKey];
    if (current == null) {
      throw StateError('Mock transaction not found.');
    }

    const allowed = <MockPaymentStatus, Set<MockPaymentStatus>>{
      MockPaymentStatus.draft: {MockPaymentStatus.awaitingConfirmation},
      MockPaymentStatus.awaitingConfirmation: {
        MockPaymentStatus.submitted,
        MockPaymentStatus.failed,
        MockPaymentStatus.expired,
      },
      MockPaymentStatus.submitted: {
        MockPaymentStatus.pending,
        MockPaymentStatus.failed,
        MockPaymentStatus.expired,
      },
      MockPaymentStatus.pending: {
        MockPaymentStatus.succeeded,
        MockPaymentStatus.failed,
        MockPaymentStatus.reversed,
      },
      MockPaymentStatus.succeeded: {MockPaymentStatus.reversed},
    };
    if (!(allowed[current.status]?.contains(next) ?? false)) {
      throw StateError('Invalid mock transaction state transition.');
    }

    final updated = current.withStatus(next);
    _byIdempotencyKey[idempotencyKey] = updated;
    return updated;
  }

  List<MockPaymentTransaction> get transactions =>
      List.unmodifiable(_byIdempotencyKey.values);
}
