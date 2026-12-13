import 'package:material_ui/material_ui.dart';

import '../../core/security/local_auth_service.dart';
import '../../core/security/permissions.dart';
import '../../core/ui/qamvio_ui.dart';
import '../parties/party_page.dart';
import '../sales/sales_page.dart';
import '../reports/reports_page.dart';
import '../v15/quick_stock_pages.dart';
import '../v15/statement_pages.dart';

/// Restricted landing for Cashier, Salesman and Viewer accounts.
/// Every page is filtered through the same access rules as the main navigation.
class RoleHomePage extends StatelessWidget {
  const RoleHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = LocalAuthService.instance.current;

    // A Salesman login without a linked salesman record would open pages that
    // cannot be scoped to that salesman. Show a clear message instead.
    if (user?.role == UserRole.salesman &&
        (user?.salesmanId.isEmpty ?? true)) {
      return Scaffold(
        appBar: AppBar(
          title: Text('QAMVIO • ${user?.role.label ?? ''}'),
          actions: [
            IconButton(
              tooltip: 'Lock / Logout',
              onPressed: () => LocalAuthService.instance.logout(),
              icon: const Icon(Icons.lock_outline_rounded),
            ),
          ],
        ),
        body: const QamvioEmptyState(
          icon: Icons.link_off_rounded,
          title: 'Account not linked',
          subtitle:
              'This Salesman login is not linked to a Salesman record. '
              'Ask the Admin to link it from Users / Login.',
        ),
      );
    }

    final items = <(AppPage, IconData, String, Widget)>[
      (AppPage.saleInvoice,Icons.point_of_sale_rounded,'Sales / Cash Report',const SalesPage()),
      (AppPage.customers,Icons.groups_rounded,'Customers',const PartyPage(type:PartyType.customer)),
      (AppPage.customerLoans,Icons.credit_score_rounded,'Customer Loans',const CustomerLoansV15Page()),
      (AppPage.customerStatement,Icons.receipt_long_rounded,'Customer Statement',const CustomerStatementPage()),
      (AppPage.salesmanStatement,Icons.assignment_ind_rounded,'Salesman Statement',const SalesmanStatementPage()),
      (AppPage.stock,Icons.inventory_2_rounded,'Stock',const StockPage()),
      (AppPage.stockLedger,Icons.format_list_numbered_rounded,'Stock Ledger',const StockLedgerPage()),
      (AppPage.reports,Icons.analytics_rounded,'Reports',const ReportsPage()),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF2F5FB),
      appBar: AppBar(
        title: Text('QAMVIO • ${user?.role.label ?? ''}'),
        actions: [
          if(Permissions.canOpen(AppPage.quickSearch))
            IconButton(
              tooltip:'Quick Search',
              onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const QuickSearchPage())),
              icon:const Icon(Icons.search_rounded),
            ),
          IconButton(
            tooltip: 'Lock / Logout',
            onPressed: () => LocalAuthService.instance.logout(),
            icon: const Icon(Icons.lock_outline_rounded),
          ),
        ],
      ),
      bottomNavigationBar:NavigationBar(
        height:68,selectedIndex:0,
        onDestinationSelected:(index) async {
          Future<void> open(AppPage page,Widget widget) async {
            if(!Permissions.canOpen(page)){
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('This page is not available for your login role.')));
              return;
            }
            await Navigator.push(context,MaterialPageRoute(builder:(_)=>widget));
          }
          switch(index){
            case 0: break;
            case 1: await open(AppPage.saleInvoice,const SalesPage()); break;
            case 2: await open(AppPage.stock,const StockPage()); break;
            case 3:
              if(Permissions.canOpen(AppPage.customers)) {
                await open(AppPage.customers,const PartyPage(type:PartyType.customer));
              } else if(Permissions.canOpen(AppPage.salesmanStatement)) {
                await open(AppPage.salesmanStatement,const SalesmanStatementPage());
              } else if(Permissions.canOpen(AppPage.customerStatement)) {
                await open(AppPage.customerStatement,const CustomerStatementPage());
              }
              break;
            case 4:
              await showModalBottomSheet<void>(
                context:context,showDragHandle:true,
                builder:(sheetContext)=>SafeArea(child:Wrap(children:[
                  const ListTile(title:Text('More',style:TextStyle(fontWeight:FontWeight.w900))),
                  for(final item in items.where((e)=>Permissions.canOpen(e.$1)))
                    ListTile(leading:Icon(item.$2),title:Text(item.$3),onTap:(){
                      Navigator.pop(sheetContext);
                      Navigator.push(context,MaterialPageRoute(builder:(_)=>item.$4));
                    }),
                  ListTile(leading:const Icon(Icons.logout_rounded),title:const Text('Login / Logout'),onTap:(){
                    Navigator.pop(sheetContext);LocalAuthService.instance.logout();
                  }),
                ])),
              );
              break;
          }
        },
        destinations:const [
          NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home_rounded),label:'Home'),
          NavigationDestination(icon:Icon(Icons.point_of_sale_outlined),selectedIcon:Icon(Icons.point_of_sale_rounded),label:'Sale'),
          NavigationDestination(icon:Icon(Icons.inventory_2_outlined),selectedIcon:Icon(Icons.inventory_2_rounded),label:'Stock'),
          NavigationDestination(icon:Icon(Icons.people_outline_rounded),selectedIcon:Icon(Icons.people_rounded),label:'People'),
          NavigationDestination(icon:Icon(Icons.more_horiz_rounded),label:'More'),
        ],
      ),
      body: ListView(
        padding: QamvioUi.pagePadding,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF111827), Color(0xFF3730A3)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'QAMVIO POS',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'SIGNED IN • ${user?.loginId ?? ''} • ${user?.role.label ?? ''}',
                  style: const TextStyle(
                    color: Color(0xFFCBD5E1),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  user?.role==UserRole.viewer?'View only':'Restricted pages',
                  style: TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          for (final it in items.where((e) => Permissions.canOpen(e.$1)))
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(it.$2, color: const Color(0xFF4F46E5)),
                title: Text(
                  it.$3,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => it.$4),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
