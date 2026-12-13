import 'local_auth_service.dart';

/// Role-based page access rules.
/// Admin -> every section; Cashier -> Sales and Customers;
/// Salesman -> only their own Sales and Salesman Statement.
enum AppPage {
  dashboard,
  quickSearch,
  saleInvoice,
  paymentHub,
  fuelPump,
  stock,
  stockLedger,
  products,
  purchases,
  discounts,
  salesmen,
  customers,
  customerLoans,
  customerStatement,
  suppliers,
  supplierStatement,
  expenses,
  salesmanLoans,
  salesmanStatement,
  capital,
  dailyClosing,
  cashBook,
  reports,
  recycleBin,
  deleteEntry,
  safetyCenter,
  userManagement,
  backup,
}

class Permissions {
  Permissions._();

  static const _cashierPages={
    AppPage.saleInvoice,
    AppPage.customers,
    AppPage.customerLoans,
    AppPage.customerStatement,
  };
  static const _salesmanPages={
    AppPage.saleInvoice,
    AppPage.salesmanStatement,
  };

  static const _managerBlocked={
    AppPage.userManagement,
    AppPage.backup,
    AppPage.safetyCenter,
    AppPage.deleteEntry,
    AppPage.recycleBin,
    AppPage.capital,
  };

  static const _viewerPages={
    AppPage.quickSearch,
    AppPage.saleInvoice,
    AppPage.stock,
    AppPage.stockLedger,
    AppPage.customerStatement,
    AppPage.salesmanStatement,
    AppPage.reports,
  };

  static bool canOpen(AppPage page) {
    final user=LocalAuthService.instance.current;
    if(user==null||!user.active) return false;
    switch(user.role) {
      case UserRole.admin:
        return true;
      case UserRole.manager:
        return !_managerBlocked.contains(page);
      case UserRole.viewer:
        return _viewerPages.contains(page);
      case UserRole.cashier:
        return _cashierPages.contains(page);
      case UserRole.salesman:
        return _salesmanPages.contains(page);
    }
  }

  static List<AppPage> visiblePages()=>[
    for(final p in AppPage.values)
      if(canOpen(p)) p,
  ];
}
