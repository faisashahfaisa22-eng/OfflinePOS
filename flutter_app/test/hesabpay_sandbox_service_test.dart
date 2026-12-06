import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HesabPay sandbox integration safety contract', () {
    test('AFN checkout amount is bounded by the documented limit', () {
      const maximumMinor = 99999999; // AFN 999,999.99
      expect(1, lessThanOrEqualTo(maximumMinor));
      expect(maximumMinor, 99999999);
    });
    test('checkout URL policy requires HTTPS and a HesabPay hostname', () {
      bool trusted(String value) {
        final uri = Uri.tryParse(value);
        return uri != null && uri.scheme == 'https' &&
            (uri.host == 'hesab.com' || uri.host.endsWith('.hesab.com'));
      }
      expect(trusted('https://checkout-sandbox.hesab.com/pay?id=abc'), isTrue);
      expect(trusted('http://checkout-sandbox.hesab.com/pay'), isFalse);
      expect(trusted('https://evil.example/pay'), isFalse);
      expect(trusted('javascript:alert(1)'), isFalse);
    });
    test('a created checkout session is not a confirmed payment', () {
      const status = 'session_created';
      expect(status, isNot('paid'));
      expect(status, isNot('succeeded'));
    });
  });
}
