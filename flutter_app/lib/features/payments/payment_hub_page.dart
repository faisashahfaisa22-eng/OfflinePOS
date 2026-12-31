import 'package:qamvio_pos/core/localization/pashto.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/cloud/cloud_account.dart';
import '../../core/security/local_auth_service.dart';
import 'sandbox/mock_payment_service.dart';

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
  String _currency = 'AFN';
  final List<Map<String, dynamic>> _serverHistory = [];
  bool _sending = false;
  bool _checkingServer = false;
  bool _refreshingHistory = false;
  String _serverStatus = posText('Not checked');

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _checkServerStatus() async {
    if (_checkingServer) return;
    setState(() {
      _checkingServer = true;
      _serverStatus = posText('Checking...');
    });
    try {
      final session = Supabase.instance.client.auth.currentSession;
      if (session == null) {
        throw StateError(posText('Sign in to your QAMVIO cloud account first.'));
      }
      await Supabase.instance.client
          .from('qamvio_pay_mock_transactions')
          .select('transaction_id')
          .limit(1);
      if (!mounted) return;
      setState(() => _serverStatus = posText('Connected — authenticated test database'));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _serverStatus = posText('Connection check failed: @0', [posError(error)]));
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
        throw StateError(posText('Sign in to your QAMVIO cloud account first.'));
      }
      final rows = await Supabase.instance.client
          .from('qamvio_pay_mock_transactions')
          .select('transaction_id, amount_minor, currency, status, test_only, created_at')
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
                'status': row['status'],
                'testOnly': row['test_only'],
                'createdAt': row['created_at'],
              }));
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(posText('Loaded @0 server test records.', [_serverHistory.length]))),
      );
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(posText('History refresh failed: @0', [posError(error)]))),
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
        title: Text(posText('Test transaction details')),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _detailLine(posText('Transaction ID'), '${record['transactionId'] ?? '-'}'),
              _detailLine(posText('Amount'), '${record['currency'] ?? ''} ${(((record['amountMinor'] ?? 0) as num) / 100).toStringAsFixed(2)}'),
              _detailLine(posText('Status'), posText(record['status']?.toString() ?? '-')),
              _detailLine(posText('Created'), '${record['createdAt'] ?? '-'}'),
              _detailLine(posText('Test only'), record['testOnly'] == true ? posText('YES') : posText('Not confirmed')),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(posText('Close')),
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
        SnackBar(content: Text(posText('Enter a valid amount, e.g. 125.00'))),
      );
      return;
    }
    if (_sandbox.isFrozen || _sending) return;

    final localUser = LocalAuthService.instance.current;
    if (localUser == null) return;
    final passwordController = TextEditingController();
    final password = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(posText('Verify your account')),
        content: TextField(
          controller: passwordController,
          autofocus: true,
          obscureText: true,
          decoration: InputDecoration(
            labelText: posText('Current QAMVIO password'),
          ),
          onSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(posText('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, passwordController.text),
            child: Text(posText('Verify & continue')),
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
              ? posText('Confirm your existing cloud account first, then sign in again.')
              : posText('Cloud account sign-in failed (@0). Check internet and cloud account confirmation.', [cloudResult]),
        );
      }

      final key =
          'QAMVIO-${DateTime.now().microsecondsSinceEpoch}-${_serverHistory.length}';
      final response = await Supabase.instance.client.functions.invoke(
        'qamvio-pay-sandbox',
        body: {'amountMinor': amountMinor, 'currency': _currency},
        headers: {'Idempotency-Key': key},
      );
      if (response.status < 200 || response.status >= 300) {
        throw StateError(posText('Sandbox returned HTTP @0.', [response.status]));
      }
      final data = Map<String, dynamic>.from(response.data as Map);
      if (data['testOnly'] != true || data['transactionId'] == null) {
        throw StateError(posText('Unexpected sandbox response; no payment was recorded in the app.'));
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
        SnackBar(content: Text(posText('Test record saved: @0', [data['transactionId']]))),
      );
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(posText('Sandbox request failed: @0', [posError(error)]))),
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
        title: Text(posText('QAMVIO Pay & Banking')),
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
                        posText('Internal test screen only. No bank, wallet, QR, provider or real-money transaction is connected.'),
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
          _sectionTitle(context, posText('Three connected services')),
          const SizedBox(height: 8),
          _featureCard(
            context,
            icon: Icons.point_of_sale_rounded,
            title: posText('POS & Invoices'),
            detail:
                posText('Create sales, invoices and customer balances. Every future digital payment must reference one invoice.'),
            status: posText('POS foundation'),
          ),
          _featureCard(
            context,
            icon: Icons.qr_code_2_rounded,
            title: posText('Payment Gateway'),
            detail:
                posText('Hosted checkout, provider QR, payment confirmation, receipts and invoice reconciliation after partner approval.'),
            status: posText('Planned integration'),
          ),
          _featureCard(
            context,
            icon: Icons.account_balance_rounded,
            title: posText('Bank Integration'),
            detail:
                posText('Bank transfer requests and status tracking through licensed partners and their approved server APIs.'),
            status: posText('Partner onboarding required'),
          ),
          const SizedBox(height: 16),
          _sectionTitle(context, posText('Mock payment request')),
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
                    decoration: InputDecoration(
                      labelText: posText('Test amount'),
                      hintText: '125.00',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _currency,
                    decoration: InputDecoration(
                      labelText: posText('Test currency'),
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'AFN', child: Text('AFN')),
                      DropdownMenuItem(value: 'USD', child: Text('USD')),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _currency = value);
                    },
                  ),
                  const SizedBox(height: 12),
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
                        ? posText('Connecting to secure sandbox...')
                        : posText('Create test request')),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(posText('Emergency sandbox freeze')),
                    subtitle: Text(
                      posText('Blocks creation and progression of test requests.'),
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
          _sectionTitle(context, posText('Server connection')),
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
                    label: Text(_checkingServer ? posText('Checking...') : posText('Server Status Test')),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _sectionTitle(context, posText('Test request history'))),
              IconButton(
                tooltip: posText('Refresh server history'),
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
                  '${record['transactionId']}\\n${record['status']}',
                ),
                isThreeLine: true,
                trailing: Chip(label: Text(posText('SERVER TEST'))),
              ),
            ),
          if (transactions.isEmpty && _serverHistory.isEmpty)
            Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text(
                  posText('No test requests yet. Create one above to verify the sandbox screen.'),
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
                  trailing: Chip(label: Text(posText('TEST'))),
                ),
              ),
          const SizedBox(height: 12),
          Text(
            posText('A test request is not a payment receipt and does not mark a POS invoice as paid. Live processing stays disabled until partner, legal, security and reconciliation approvals are complete.'),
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
