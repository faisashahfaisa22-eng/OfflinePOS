import 'package:material_ui/material_ui.dart';

import 'sandbox/mock_payment_service.dart';

/// Internal-only payment foundation screen.
/// This page uses synthetic in-memory records and never calls a provider.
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

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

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
      '\$currency \${(minor / 100).toStringAsFixed(2)}';

  void _createMockPayment() {
    final amountMinor = _toMinorUnits(_amountController.text);
    if (amountMinor == null || amountMinor <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount, e.g. 125.00')),
      );
      return;
    }
    final key =
        'QAMVIO-\${DateTime.now().microsecondsSinceEpoch}-\${_sandbox.transactions.length}';
    try {
      _sandbox.create(
        amountMinor: amountMinor,
        currency: _currency,
        idempotencyKey: key,
      );
      setState(() {});
    } on Object catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sandbox rejected request: \$error')),
      );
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
                        'Internal test screen only. No bank, wallet, QR, '
                        'provider or real-money transaction is connected.',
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
                'Hosted checkout, provider QR, payment confirmation, receipts '
                'and invoice reconciliation after partner approval.',
            status: 'Planned integration',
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
                    decoration: const InputDecoration(
                      labelText: 'Test amount',
                      hintText: '125.00',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _currency,
                    decoration: const InputDecoration(
                      labelText: 'Test currency',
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
                    onPressed:
                        _sandbox.isFrozen ? null : _createMockPayment,
                    icon: const Icon(Icons.add_card_rounded),
                    label: const Text('Create test request'),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Emergency sandbox freeze'),
                    subtitle: const Text(
                      'Blocks creation and progression of test requests.',
                    ),
                    value: _sandbox.isFrozen,
                    onChanged: (value) {
                      setState(() => _sandbox.setEmergencyFreeze(value));
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _sectionTitle(context, 'Test request history'),
          const SizedBox(height: 8),
          if (transactions.isEmpty)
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
                    '\${transaction.id}\\n\${transaction.status.name}',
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
            child: Text('\$detail\\n\$status'),
          ),
          isThreeLine: true,
        ),
      );
}
