import '../database/app_database.dart';
import 'local_auth_service.dart';

/// Admin-gated application service for the one-time opening-balance conversion.
/// The database method itself is intentionally role-agnostic.
class SalesmanOpeningBalanceService {
  SalesmanOpeningBalanceService._();

  static final SalesmanOpeningBalanceService instance=SalesmanOpeningBalanceService._();

  void _requireAdmin() {
    if(!LocalAuthService.instance.isAdmin) {
      throw StateError('Admin only');
    }
  }

  Future<Map<String,Object?>> preview() async {
    _requireAdmin();
    return AppDatabase.instance.previewManualSalesmanLoansAsOpening();
  }

  Future<int> convert() async {
    _requireAdmin();
    return AppDatabase.instance.markManualSalesmanLoansAsOpening();
  }
}
