import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/cloud/cloud_account.dart';
import '../../core/security/local_auth_service.dart';
import 'sandbox/mock_payment_service.dart';
import 'sandbox/hesabpay_sandbox_service.dart';

/// Internal-only payment foundation screen.
/// This page stores synthetic sandbox records through the authenticated Edge Function.
/// It never contacts a bank, wallet, card network, or payment provider.
class PaymentHubPage extends StatefulWidget {
  const PaymentHubPage({super.key});

  @override
  State<PaymentHubPage> createState() => _PaymentHubPageState();
}

class _PaymentHubPageState extends State<PaymentHubPage> {
  final MockPaymentService _sandbox = MockPaymentService();
  final TextEditingController _amountController =
      TextEditingController(text: '125.00');
  final TextEditingController _afnRateController = TextEditingController();
  String _currency = 'AFN';
  String _tradeSide = 'buy';
  final List<Map<String, dynamic>> _serverHistory = [];
  bool _sending = false;
  bool _openingHesabPay = false;
  bool _checkingServer = false;
  bool _refreshingHistory = false;
  String _serverStatus = 'Not checked';

  @override
  void dispose() {
    _amountController.dispose();
    _afnRateController.dispose();
    super.dispose();
  }

  Future<void> _createHesabPaySandboxCheckout() async {
    if (_openingHesabPay || _sending) return;
    final amountMinor = _toMinorUnits(_amountController.text);
    if (amountMinor == null || amountMinor <= 0 || amountMinor > 99999999) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid AFN amount up to 999,999.99.')),
      );
      return;
    }
    if (Supabase.instance.client.auth.currentSession == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to your QAMVIO cloud account first.')),
      );
      return;
    }

    setState(() => _openingHesabPay = true);
    try {
      final key = 'QAMVIO-HESABPAY-${DateTime.now().microsecondsSinceEpoch}';
      final checkout = await HesabPaySandboxService().createAfnCheckout(
        amountMinor: amountMinor,
        idempotencyKey: key,
      );
      final opened = await launchUrl(
        checkout.checkoutUrl,
        mode: LaunchMode.externalApplication,
      );
      if (!opened) {
        throw StateError('Could not open the HesabPay sandbox checkout URL.');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'HesabPay sandbox session created: ${checkout.sessionId}. '
            'This is not a payment confirmation.',
          ),
          duration: const Duration(seconds: 7),
        ),
      );
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('HesabPay sandbox failed: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _openingHesabPay = false);
    }
  }

  Future<void> _checkServerStatus() async {
    if (_checkingServer) return;
    setState(() {
      _checkingServer = true;
      _serverStatus = 'Checking...';
    });
    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session == null) {
        throw StateError('Sign in to your QAMVIO cloud account first.');
      }
      await Supabase.instance.client
          .from('qamvio_pay_mock_transactions')
          .select('transaction_id')
          .limit(1);
      if (!mounted) return;
      setState(() => _serverStatus = 'Connected — authenticated test database');
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _serverStatus = 'Connection check failed: $error');
    } finally {
      if (mounted) setState(() => _checkingServer = false);
    }
  }

  Future<void> _refreshHistory() async {
    if (_refreshingHistory) return;
    setState(() => _refreshingHistory = true);
    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session == null) {
        throw StateError('Sign in to your QAMVIO cloud account first.');
      }
      final rows = await Supabase.instance.client
          .from('qamvio_pay_mock_transactions')
          .select('transaction_id, amount_minor, currency, trade_side, afn_rate_minor, status, test_only, created_at')
          .order('created_at', ascending: false)
          .limit(50);
      if (!mounted) return;
      setState(() {
        _serverHistory
          ..clear()
          ..addAll(List<Map<String, dynamic>>.from(rows).map((row) => {
                'transactionId': row['transaction_id'],
                'amountMinor': row['amount_minor'],
                'currency': row['currency'],
                'tradeSide': row['trade_side'],
                'afnRateMinor': row['afn_rate_minor'],
                'status': row['status'],
                'testOnly': row['test_only'],
                'createdAt': row['created_at'],
              }));
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Loaded ${_serverHistory.length} server test records.')),
      );
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('History refresh failed: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _refreshingHistory = false);
    }
  }

  void _showTransactionDetails(Map<String, dynamic> record) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Test transaction details'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _detailLine('Transaction ID', '${record['transactionId'] ?? '-'}'),
              _detailLine('Amount', '${record['currency'] ?? ''} ${(((record['amountMinor'] ?? 0) as num) / 100).toStringAsFixed(2)}'),
              if (record['currency'] == 'USDT') ...[
                _detailLine('Sandbox action', '${record['tradeSide'] ?? '-'} USDT'),
                _detailLine('Test rate', '1 USDT = ${(((record['afnRateMinor'] ?? 0) as num) / 100).toStringAsFixed(2)} AFN'),
              ],
              _detailLine('Status', '${record['status'] ?? '-'}'),
              _detailLine('Created', '${record['createdAt'] ?? '-'}'),
              _detailLine('Test only', record['testOnly'] == true ? 'YES' : 'Not confirmed'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _detailLine(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text('$label: $value'),
      );

  int? _toMinorUnits(String value) {
    final normalized = value.trim().replaceAll(',', '.');
    final parts = normalized.split('.');
    if (parts.length > 2 || parts.first.isEmpty) return null;
    if (!RegExp(r'^\d+$').hasMatch(parts.first)) return null;
    final fraction = parts.length == 1 ? '' : parts[1];
    if (fraction.length > 2 ||
        (fraction.isNotEmpty && !RegExp(r'^\d+$').hasMatch(fraction))) {
      return null;
    }
    final padded = fraction.padRight(2, '0');
    return int.tryParse(parts.first) == null
        ? null
        : int.parse(parts.first) * 100 +
            (padded.isEmpty ? 0 : int.parse(padded));
  }

  String _money(int minor, String currency) =>
      '$currency ${(minor / 100).toStringAsFixed(2)}';

  Future<void> _createMockPayment() async {
    final amountMinor = _toMinorUnits(_amountController.text);
    if (amountMinor == null || amountMinor <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount, e.g. 125.00')),
      );
      return;
    }
    if (_sandbox.isFrozen || _sending) return;
    int? afnRateMinor;
    if (_currency == 'USDT') {
      afnRateMinor = _toMinorUnits(_afnRateController.text);
      if (afnRateMinor == null || afnRateMinor <= 0 || afnRateMinor > 100000000) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a valid test AFN rate for 1 USDT.')),
        );
        return;
      }
    }

    final localUser = LocalAuthService.instance.current;
    if (localUser == null) return;
    final passwordController = TextEditingController();
    final password = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Verify your account'),
        content: TextField(
          controller: passwordController,
          autofocus: true,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Current QAMVIO password',
          ),
          onSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, passwordController.text),
            child: const Text('Verify & continue'),
          ),
        ],
      ),
    );
    passwordController.dispose();
    if (!mounted || password == null || password.isEmpty) return;

    setState(() => _sending = true);
    try {
      // Re-check the local password without changing or exporting the DEK.
      await LocalAuthService.instance.verifyCurrentCredentials(password);

      // This is the existing Supabase Auth account used by QAMVIO cloud backup.
      // It provides a genuine JWT; the publishable key alone is never identity.
      final cloudResult = await CloudAccount.signIn(localUser.loginId, password);
      if (cloudResult != CloudSignInResult.signedIn ||
          Supabase.instance.client.auth.currentSession == null) {
        throw StateError(
          cloudResult == CloudSignInResult.needsConfirmation
              ? 'Confirm your existing cloud account first, then sign in again.'
              : 'Cloud account sign-in failed ($cloudResult). Check internet and cloud account confirmation.',
        );
      }

      final key =
          'QAMVIO-${DateTime.now().microsecondsSinceEpoch}-${_serverHistory.length}';
      final response = await Supabase.instance.client.functions.invoke(
        'qamvio-pay-sandbox',
        body: {
          'amountMinor': amountMinor,
          'currency': _currency,
          if (_currency == 'USDT') 'tradeSide': _tradeSide,
          if (_currency == 'USDT') 'afnRateMinor': afnRateMinor,
        },
        headers: {'Idempotency-Key': key},
      );
      if (response.status < 200 || response.status >= 300) {
        throw StateError('Sandbox returned HTTP ${response.status}.');
      }
      final data = Map<String, dynamic>.from(response.data as Map);
      if (data['testOnly'] != true || data['transactionId'] == null) {
        throw StateError('Unexpected sandbox response; no payment was recorded in the app.');
      }

      // Keep the UI history explicitly marked as synthetic test records.
      _sandbox.create(
        amountMinor: amountMinor,
        currency: _currency,
        idempotencyKey: key,
      );
      if (!mounted) return;
      setState(() => _serverHistory.insert(0, data));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Test record saved: ${data['transactionId']}')),
      );
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sandbox request failed: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final transactions = _sandbox.transactions.reversed.toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('QAMVIO Pay & Banking'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: theme.colorScheme.error),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded,
                    color: theme.colorScheme.onErrorContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        MockPaymentService.safetyLabel,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Sandbox testing only. HesabPay hosted AFN checkout is available after '
                        'merchant setup and server-side API key configuration. No live funds are processed.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _sectionTitle(context, 'Three connected services'),
          const SizedBox(height: 8),
          _featureCard(
            context,
            icon: Icons.point_of_sale_rounded,
            title: 'POS & Invoices',
            detail:
                'Create sales, invoices and customer balances. Every future '
                'digital payment must reference one invoice.',
            status: 'POS foundation',
          ),
          _featureCard(
            context,
            icon: Icons.qr_code_2_rounded,
            title: 'Payment Gateway',
            detail:
                'HesabPay sandbox hosted AFN checkout sessions. Payment '
                'confirmation, webhooks and invoice reconciliation are not enabled.',
            status: 'Sandbox adapter — configuration pending',
          ),
          _featureCard(
            context,
            icon: Icons.account_balance_rounded,
            title: 'Bank Integration',
            detail:
                'Bank transfer requests and status tracking through licensed '
                'partners and their approved server APIs.',
            status: 'Partner onboarding required',
          ),
          const SizedBox(height: 16),
          _sectionTitle(context, 'Mock payment request'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _amountController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Test amount',
                      hintText: '125.00',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _currency,
                    decoration: const InputDecoration(
                      labelText: 'Test currency',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'AFN', child: Text('AFN')),
                      DropdownMenuItem(value: 'USD', child: Text('USD')),
                      DropdownMenuItem(value: 'USDT', child: Text('USDT — test only')),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _currency = value);
                    },
                  ),
                  if (_currency == 'USDT') ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _tradeSide,
                      decoration: const InputDecoration(
                        labelText: 'Sandbox action',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'buy', child: Text('Buy USDT (test)')),
                        DropdownMenuItem(value: 'sell', child: Text('Sell USDT (test)')),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _tradeSide = value);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _afnRateController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Test rate: AFN for 1 USDT',
                        hintText: 'Enter your own test rate',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                    Builder(builder: (context) {
                      final amount = _toMinorUnits(_amountController.text);
                      final rate = _toMinorUnits(_afnRateController.text);
                      final valid = amount != null && rate != null && amount > 0 && rate > 0;
                      final afnMinor = valid ? ((amount * rate) / 100).round() : 0;
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(valid
                            ? 'Estimated ${_tradeSide == 'buy' ? 'cost' : 'proceeds'}: AFN ${(afnMinor / 100).toStringAsFixed(2)}\\nTEST CALCULATION ONLY — NOT A LIVE MARKET QUOTE'
                            : 'Enter a USDT amount and test AFN rate to calculate.'),
                      );
                    }),
                  ],
                  const SizedBox(height: 12),
                  if (_currency == 'AFN') ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _openingHesabPay || _sending
                          ? null
                          : _createHesabPaySandboxCheckout,
                      icon: _openingHesabPay
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.open_in_browser_rounded),
                      label: Text(_openingHesabPay
                          ? 'Creating HesabPay sandbox session...'
                          : 'Pay with HesabPay (Sandbox)'),
                    ),
                  ],
                  FilledButton.icon(
                    onPressed: _sandbox.isFrozen || _sending
                        ? null
                        : _createMockPayment,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.add_card_rounded),
                    label: Text(_sending
                        ? 'Connecting to secure sandbox...'
                        : 'Create test request'),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Emergency sandbox freeze'),
                    subtitle: const Text(
                      'Blocks creation and progression of test requests.',
                    ),
                    value: _sandbox.isFrozen,
                    onChanged: _sending
                        ? null
                        : (value) {
                            setState(() => _sandbox.setEmergencyFreeze(value));
                          },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _sectionTitle(context, 'Server connection'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_serverStatus),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _checkingServer ? null : _checkServerStatus,
                    icon: _checkingServer
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.cloud_done_outlined),
                    label: Text(_checkingServer ? 'Checking...' : 'Server Status Test'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _sectionTitle(context, 'Test request history')),
              IconButton(
                tooltip: 'Refresh server history',
                onPressed: _refreshingHistory ? null : _refreshHistory,
                icon: _refreshingHistory
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final record in _serverHistory)
            Card(
              child: ListTile(
                onTap: () => _showTransactionDetails(record),
                leading: const CircleAvatar(
                  child: Icon(Icons.cloud_done_rounded),
                ),
                title: Text(
                  '${record['currency']} ${((record['amountMinor'] as num) / 100).toStringAsFixed(2)}',
                ),
                subtitle: Text(
                  '${record['transactionId']}\\n${record['status']}${record['currency'] == 'USDT' ? ' • ${record['tradeSide']} USDT' : ''}',
                ),
                isThreeLine: true,
                trailing: const Chip(label: Text('SERVER TEST')),
              ),
            ),
          if (transactions.isEmpty && _serverHistory.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text(
                  'No test requests yet. Create one above to verify the '
                  'sandbox screen.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else
            for (final transaction in transactions)
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.science_rounded),
                  ),
                  title: Text(_money(
                    transaction.amountMinor,
                    transaction.currency,
                  )),
                  subtitle: Text(
                    '${transaction.id}\n${transaction.status.name}',
                  ),
                  isThreeLine: true,
                  trailing: const Chip(label: Text('TEST')),
                ),
              ),
          const SizedBox(height: 12),
          Text(
            'A test request is not a payment receipt and does not mark a POS '
            'invoice as paid. Live processing stays disabled until partner, '
            'legal, security and reconciliation approvals are complete.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) => Text(
        title,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
            ),
      );

  Widget _featureCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String detail,
    required String status,
  }) =>
      Card(
        child: ListTile(
          leading: CircleAvatar(child: Icon(icon)),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('$detail\n$status'),
          ),
          isThreeLine: true,
        ),
      );
}
