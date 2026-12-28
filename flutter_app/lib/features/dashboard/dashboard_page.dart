import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show Clipboard;
import 'package:intl/intl.dart';

import '../../core/cloud/cloud_backup_service.dart';
import '../../core/database/app_database.dart';
import '../../core/localization/app_strings.dart';
import '../../core/localization/language_controller.dart';
import '../../core/security/local_auth_service.dart';
import '../../core/security/permissions.dart';
import '../../core/share/whatsapp_share.dart';
import '../../core/ui/qamvio_ui.dart';
import '../about_pos.dart';
import '../cloud/cloud_page.dart';
import '../expenses/expenses_page.dart';
import '../fuel/fuel_page.dart';
import '../parties/party_page.dart';
import '../payments/payment_hub_page.dart';
import '../products/products_page.dart';
import '../purchases/purchases_page.dart';
import '../reports/reports_page.dart';
import '../sales/sales_page.dart';
import '../salesmen/salesmen_page.dart';
import '../users/users_page.dart';
import '../v15/admin_pages.dart';
import '../v15/finance_pages.dart';
import '../v15/quick_stock_pages.dart';
import '../v15/statement_pages.dart';

double _d(dynamic v)=>v is num?v.toDouble():double.tryParse(v?.toString()??'')??0;
String _m(dynamic v)=>QamvioUi.money(v);

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState()=>_DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<Map<String,dynamic>> future;
  Timer? clock;
  DateTime now=DateTime.now();

  @override
  void initState() {
    super.initState();
    future=_load();
    clock=Timer.periodic(const Duration(seconds:1),(_) {
      if(mounted) setState(()=>now=DateTime.now());
    });
  }

  @override
  void dispose() {
    clock?.cancel();
    super.dispose();
  }

  Future<Map<String,dynamic>> _load() async {
    final db=await AppDatabase.instance.database;
    Future<double> scalar(String sql,[List<Object?> args=const []]) async {
      final r=await db.rawQuery(sql,args);
      return r.isEmpty?0:_d(r.first.values.first);
    }
    final today=DateFormat('yyyy-MM-dd').format(DateTime.now());
    final thisMonday=DateTime.now().subtract(Duration(days:DateTime.now().weekday-1));
    final weekStart=DateFormat('yyyy-MM-dd').format(DateTime(thisMonday.year,thisMonday.month,thisMonday.day));
    final prevStart=DateFormat('yyyy-MM-dd').format(thisMonday.subtract(const Duration(days:7)));
    final prevEnd=DateFormat('yyyy-MM-dd').format(thisMonday.subtract(const Duration(days:1)));

    final stock=await scalar('SELECT COALESCE(SUM(stock*cost),0) FROM products');
    final receivable=await scalar('SELECT COALESCE(SUM(balance),0) FROM customers');
    final payable=await scalar('SELECT COALESCE(SUM(balance),0) FROM suppliers');
    final capital=await scalar('SELECT COALESCE(SUM(amount),0) FROM capital');
    final sales=await scalar('SELECT COALESCE(SUM(total),0) FROM sales');
    final discounts=await scalar('SELECT COALESCE(SUM(discount),0) FROM sales');
    final explicitExpenses=await scalar('SELECT COALESCE(SUM(amount),0) FROM expenses');
    final saleExpenses=await scalar('SELECT COALESCE(SUM(oil+other),0) FROM sales');
    final salesmanLoans=await scalar(
      "SELECT COALESCE(SUM(CASE WHEN type='payment' THEN -amount ELSE amount END),0) "
      "FROM salesman_loans WHERE COALESCE(source,'manual') NOT IN ('sale_due','sale_recovery')",
    );

    final cashSales=await scalar('SELECT COALESCE(SUM(paid-oil-other),0) FROM sales');
    final purchaseCash=await scalar('SELECT COALESCE(SUM(paid),0) FROM purchases');
    final openingCashRows=await db.query('settings',columns:['value'],where:'key=?',whereArgs:['opening_cash'],limit:1);
    final openingCash=openingCashRows.isEmpty?0:_d(openingCashRows.first['value']);
    // Opening cash is the real cash available when QAMVIO started; debt ledgers are not cash.
    final cash=openingCash+cashSales-purchaseCash-explicitExpenses;
    final owedToMe=receivable+salesmanLoans;
    final position=owedToMe+stock+cash-payable-capital;

    final todaySales=await scalar('SELECT COALESCE(SUM(total),0) FROM sales WHERE business_date=?',[today]);
    final todayCash=await scalar('SELECT COALESCE(SUM(paid),0) FROM sales WHERE business_date=?',[today]);
    final todaySaleExp=await scalar('SELECT COALESCE(SUM(oil+other),0) FROM sales WHERE business_date=?',[today]);
    final todayExp=await scalar(
      "SELECT COALESCE(SUM(amount),0) FROM expenses WHERE substr(created_at,1,10)=?",
      [today],
    );
    final todayCogs=await scalar(
      'SELECT COALESCE(SUM(si.qty*COALESCE(si.cost,0)),0) '
      'FROM sale_items si JOIN sales s ON s.id=si.sale_id WHERE s.business_date=?',
      [today],
    );
    final todayProfit=todaySales-todayCogs-todaySaleExp-todayExp;

    final weekSales=await scalar(
      'SELECT COALESCE(SUM(total),0) FROM sales WHERE business_date>=?',
      [weekStart],
    );
    final prevSales=await scalar(
      'SELECT COALESCE(SUM(total),0) FROM sales WHERE business_date BETWEEN ? AND ?',
      [prevStart,prevEnd],
    );
    Future<double> periodProfit(String from,String? to) async {
      final where=to==null?'s.business_date>=?':'s.business_date BETWEEN ? AND ?';
      final args=to==null?<Object?>[from]:<Object?>[from,to];
      final periodSales=await scalar('SELECT COALESCE(SUM(s.total),0) FROM sales s WHERE $where',args);
      final cogs=await scalar(
        'SELECT COALESCE(SUM(si.qty*COALESCE(si.cost,0)),0) '
        'FROM sale_items si JOIN sales s ON s.id=si.sale_id WHERE $where',
        args,
      );
      final saleExp=await scalar('SELECT COALESCE(SUM(s.oil+s.other),0) FROM sales s WHERE $where',args);
      final expWhere=to==null
        ?'substr(created_at,1,10)>=?'
        :'substr(created_at,1,10) BETWEEN ? AND ?';
      final exp=await scalar('SELECT COALESCE(SUM(amount),0) FROM expenses WHERE $expWhere',args);
      return periodSales-cogs-saleExp-exp;
    }
    final weekProfit=await periodProfit(weekStart,null);
    final prevProfit=await periodProfit(prevStart,prevEnd);

    final lowStock=await db.rawQuery(
      'SELECT name,stock,reorder_level FROM products '
      'WHERE reorder_level>0 AND stock<=reorder_level '
      'ORDER BY stock ASC LIMIT 12',
    );
    final topCustomers=await db.rawQuery(
      'SELECT name,balance FROM customers WHERE balance>0 ORDER BY balance DESC LIMIT 5',
    );
    final topSalesmen=await db.rawQuery(
      "SELECT sm.name,"
      "COALESCE((SELECT SUM(s.due-s.recovery) FROM sales s WHERE s.salesman_id=sm.id AND s.customer_id IS NULL),0)+"
      "COALESCE((SELECT SUM(CASE WHEN l.type='payment' THEN -l.amount ELSE l.amount END) "
      "FROM salesman_loans l WHERE l.salesman_id=sm.id "
      "AND COALESCE(l.source,'manual') NOT IN ('sale_due','sale_recovery')),0) balance "
      "FROM salesmen sm ORDER BY balance DESC LIMIT 5",
    );
    final topProducts=await db.rawQuery(
      'SELECT si.product_name name,COALESCE(SUM(si.qty),0) qty '
      'FROM sale_items si GROUP BY si.product_name ORDER BY qty DESC LIMIT 5',
    );

    final recent=<Map<String,Object?>>[];
    final recentSales=await db.rawQuery(
      'SELECT created_at,invoice_no label,total amount FROM sales ORDER BY created_at DESC LIMIT 6',
    );
    for(final x in recentSales) {
      recent.add({'date':x['created_at'],'type':'Sale','label':x['label'],'amount':x['amount']});
    }
    final recentPurchases=await db.rawQuery(
      'SELECT p.created_at,COALESCE(s.name,\'Supplier\') label,p.total amount '
      'FROM purchases p LEFT JOIN suppliers s ON s.id=p.supplier_id '
      'ORDER BY p.created_at DESC LIMIT 4',
    );
    for(final x in recentPurchases) {
      recent.add({'date':x['created_at'],'type':'Purchase','label':x['label'],'amount':x['amount']});
    }
    final recentExpenses=await db.rawQuery(
      'SELECT created_at,name label,amount FROM expenses ORDER BY created_at DESC LIMIT 4',
    );
    for(final x in recentExpenses) {
      recent.add({'date':x['created_at'],'type':'Expense','label':x['label'],'amount':x['amount']});
    }
    recent.sort((a,b)=>b['date'].toString().compareTo(a['date'].toString()));
    final recentTrim=recent.take(8).toList();

    final todayActivity=await db.rawQuery(
      'SELECT invoice_no label,total amount,created_at FROM sales WHERE business_date=? '
      'ORDER BY created_at DESC LIMIT 8',
      [today],
    );

    final days=<Map<String,dynamic>>[];
    for(var i=6;i>=0;i--) {
      final day=DateTime.now().subtract(Duration(days:i));
      final key=DateFormat('yyyy-MM-dd').format(day);
      final s=await scalar('SELECT COALESCE(SUM(total),0) FROM sales WHERE business_date=?',[key]);
      final cogs=await scalar(
        'SELECT COALESCE(SUM(si.qty*COALESCE(si.cost,0)),0) '
        'FROM sale_items si JOIN sales x ON x.id=si.sale_id WHERE x.business_date=?',
        [key],
      );
      final ex=await scalar(
        "SELECT COALESCE(SUM(amount),0) FROM expenses WHERE substr(created_at,1,10)=?",
        [key],
      );
      final se=await scalar('SELECT COALESCE(SUM(oil+other),0) FROM sales WHERE business_date=?',[key]);
      days.add({'label':DateFormat('EEE').format(day),'sales':s,'profit':s-cogs-ex-se});
    }

    final expenseMix=await db.rawQuery(
      'SELECT COALESCE(category,\'Uncategorized\') category,SUM(amount) amount '
      'FROM expenses GROUP BY category ORDER BY amount DESC LIMIT 6',
    );
    final oil=await scalar('SELECT COALESCE(SUM(oil),0) FROM sales');
    final other=await scalar('SELECT COALESCE(SUM(other),0) FROM sales');
    final mix=<Map<String,Object?>>[...expenseMix];
    if(oil>0) mix.add({'category':'Oil','amount':oil});
    if(other>0) mix.add({'category':'Extra','amount':other});

    return {
      'stock':stock,'cash':cash,'openingCash':openingCash,'receivable':receivable,
      'owedToMe':owedToMe,'payable':payable,
      'capital':capital,'position':position,'sales':sales,'discounts':discounts,
      'expenses':explicitExpenses+saleExpenses,'salesmanLoans':salesmanLoans,
      'todaySales':todaySales,'todayCash':todayCash,'todayExpenses':todayExp+todaySaleExp,
      'todayProfit':todayProfit,'weekSales':weekSales,'prevSales':prevSales,
      'weekProfit':weekProfit,'prevProfit':prevProfit,'lowStock':lowStock,
      'topCustomers':topCustomers,'topSalesmen':topSalesmen,'topProducts':topProducts,
      'recent':recentTrim,'todayActivity':todayActivity,'days':days,'expenseMix':mix,
    };
  }

  Future<void> refresh() async {
    setState(()=>future=_load());
    await future;
  }

  Future<void> showDebtBreakdown() async {
    final db=await AppDatabase.instance.database;
    final customers=await db.rawQuery(
      'SELECT name,phone,balance amount FROM customers WHERE balance>0 ORDER BY balance DESC,name COLLATE NOCASE',
    );
    final salesmen=await db.rawQuery(
      "SELECT sm.name,sm.phone,"
      "COALESCE((SELECT SUM(s.due-s.recovery) FROM sales s WHERE s.salesman_id=sm.id AND s.customer_id IS NULL),0)+"
      "COALESCE((SELECT SUM(CASE WHEN l.type='payment' THEN -l.amount ELSE l.amount END) "
      "FROM salesman_loans l WHERE l.salesman_id=sm.id "
      "AND COALESCE(l.source,'manual') NOT IN ('sale_due','sale_recovery')),0) amount "
      "FROM salesmen sm "
      "WHERE COALESCE((SELECT SUM(s.due-s.recovery) FROM sales s WHERE s.salesman_id=sm.id AND s.customer_id IS NULL),0)+"
      "COALESCE((SELECT SUM(CASE WHEN l.type='payment' THEN -l.amount ELSE l.amount END) "
      "FROM salesman_loans l WHERE l.salesman_id=sm.id "
      "AND COALESCE(l.source,'manual') NOT IN ('sale_due','sale_recovery')),0)>0 "
      "ORDER BY amount DESC,sm.name COLLATE NOCASE",
    );
    if(!mounted) return;
    await showModalBottomSheet<void>(
      context:context,
      isScrollControlled:true,
      builder:(sheetContext)=>SizedBox(
        height:MediaQuery.sizeOf(sheetContext).height*.82,
        child:Column(children:[
          Padding(
            padding:const EdgeInsets.fromLTRB(18,16,12,12),
            child:Row(children:[
              const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text('Outstanding Debts',style:TextStyle(fontSize:19,fontWeight:FontWeight.w900)),
                SizedBox(height:3),
                Text('Separate balances for every customer and salesman.'),
              ])),
              IconButton(onPressed:()=>Navigator.pop(sheetContext),icon:const Icon(Icons.close)),
            ]),
          ),
          const Divider(height:1),
          Expanded(child:ListView(
            padding:const EdgeInsets.fromLTRB(16,12,16,24),
            children:[
              _debtGroup('Customers',Icons.groups_rounded,customers),
              const SizedBox(height:14),
              _debtGroup('Salesmen',Icons.badge_rounded,salesmen),
              if(customers.isEmpty&&salesmen.isEmpty)
                const Padding(padding:EdgeInsets.all(24),child:Text('No outstanding debts found.',textAlign:TextAlign.center)),
            ],
          )),
        ]),
      ),
    );
  }

  Widget _debtGroup(String title,IconData icon,List<Map<String,Object?>> rows)=>Card(
    child:Padding(
      padding:const EdgeInsets.all(14),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Icon(icon,size:19),const SizedBox(width:8),Text(title,style:const TextStyle(fontWeight:FontWeight.w900,fontSize:16))]),
        const SizedBox(height:8),
        if(rows.isEmpty)
          const Text('No outstanding balance.',style:TextStyle(color:Color(0xFF667085)))
        else
          for(var i=0;i<rows.length;i++) ...[
            ListTile(
              contentPadding:EdgeInsets.zero,
              dense:true,
              title:Text(rows[i]['name']?.toString()??'',style:const TextStyle(fontWeight:FontWeight.w800)),
              subtitle:Text(rows[i]['phone']?.toString()??''),
              trailing:Row(
                mainAxisSize:MainAxisSize.min,
                children:[
                  Text(_m(rows[i]['amount']),style:const TextStyle(fontWeight:FontWeight.w900,color:QamvioUi.danger)),
                  const SizedBox(width:4),
                  IconButton(
                    tooltip:'Copy name and amount',
                    visualDensity:VisualDensity.compact,
                    constraints:const BoxConstraints(minWidth:36,minHeight:36),
                    padding:EdgeInsets.zero,
                    icon:const Icon(Icons.copy_rounded,size:18),
                    onPressed:() async {
                      final name=rows[i]['name']?.toString()??'';
                      final amount=_m(rows[i]['amount']);
                      await Clipboard.setData(ClipboardData(text:'$name  $amount'));
                      if(!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content:Text('Copied: $name  $amount'),
                          duration:const Duration(seconds:1),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            if(i<rows.length-1) const Divider(height:1),
          ],
      ]),
    ),
  );

  Future<void> shareBusinessReport() async {
    try {
      await WhatsAppShare.shareBusinessReport();
    } catch(e) {
      if(!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('WhatsApp: $e')));
    }
  }

  Future<void> _showPeopleMenu() async {
    final choices=<({AppPage page,String label,IconData icon,Widget widget})>[
      (page:AppPage.customers,label:'Customers',icon:Icons.groups_rounded,widget:const PartyPage(type:PartyType.customer)),
      (page:AppPage.salesmen,label:'Salesmen',icon:Icons.badge_rounded,widget:const SalesmenPage()),
      (page:AppPage.suppliers,label:'Suppliers',icon:Icons.local_shipping_rounded,widget:const PartyPage(type:PartyType.supplier)),
    ].where((item)=>Permissions.canOpen(item.page)).toList();
    if(choices.isEmpty) return;
    await showModalBottomSheet<void>(
      context:context,showDragHandle:true,
      builder:(sheetContext)=>SafeArea(child:Column(
        mainAxisSize:MainAxisSize.min,
        children:[
          const ListTile(title:Text('People',style:TextStyle(fontWeight:FontWeight.w900))),
          for(final item in choices) ListTile(
            leading:Icon(item.icon),title:Text(item.label),trailing:const Icon(Icons.chevron_right_rounded),
            onTap:(){Navigator.pop(sheetContext);_go(item.page,item.widget);},
          ),
          const SizedBox(height:8),
        ],
      )),
    );
  }

  Future<void> _go(AppPage page,Widget widget) async {
    if(!Permissions.canOpen(page)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content:Text('Your login role does not have access to this page.')),
      );
      return;
    }
    await Navigator.push(context,MaterialPageRoute(builder:(_)=>widget));
    if(mounted) refresh();
  }

  @override
  Widget build(BuildContext context) {
    final strings=LanguageController.instance.strings;
    return Scaffold(
      drawer:V15NavigationDrawer(onNavigate:_go,strings:strings),
      appBar:AppBar(
        toolbarHeight:72,
        titleSpacing:4,
        title:Column(
          crossAxisAlignment:CrossAxisAlignment.start,
          mainAxisSize:MainAxisSize.min,
          children:[
            const Text('QAMVIO',style:TextStyle(fontSize:20,fontWeight:FontWeight.w900,letterSpacing:.5)),
            Text('BUSINESS MANAGEMENT',style:TextStyle(
              fontSize:9,fontWeight:FontWeight.w800,letterSpacing:1.25,
              color:Theme.of(context).colorScheme.onSurfaceVariant,
            )),
          ],
        ),
        actions:[
          IconButton(tooltip:'Quick Search',onPressed:()=>_go(AppPage.quickSearch,const QuickSearchPage()),icon:const Icon(Icons.search_rounded)),
          IconButton(
            tooltip:'WhatsApp all debts / report',
            onPressed:shareBusinessReport,
            icon:const Icon(Icons.chat_bubble_outline_rounded),
          ),
          PopupMenuButton<AppLanguage>(
            tooltip:strings.t('language'),
            icon:const Icon(Icons.language_rounded),
            onSelected:LanguageController.instance.setLanguage,
            itemBuilder:(_)=>const [
              PopupMenuItem(value:AppLanguage.english,child:Text('English')),
              PopupMenuItem(value:AppLanguage.pashto,child:Text('پښتو')),
              PopupMenuItem(value:AppLanguage.dari,child:Text('دری')),
              PopupMenuItem(value:AppLanguage.urdu,child:Text('اردو')),
            ],
          ),
          const SizedBox(width:6),
        ],
      ),
      bottomNavigationBar:Builder(
        builder:(navContext)=>NavigationBar(
          height:68,selectedIndex:0,
          onDestinationSelected:(index){
            switch(index){
              case 0: break;
              case 1: _go(AppPage.saleInvoice,const SalesPage()); break;
              case 2: _go(AppPage.stock,const StockPage()); break;
              case 3: _showPeopleMenu(); break;
              case 4: Scaffold.of(navContext).openDrawer(); break;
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
      ),
      body:FutureBuilder<Map<String,dynamic>>(
        future:future,
        builder:(context,snapshot) {
          if(snapshot.hasError) {
            return Center(child:Padding(
              padding:const EdgeInsets.all(28),
              child:Column(mainAxisSize:MainAxisSize.min,children:[
                const Icon(Icons.cloud_off_rounded,size:42,color:QamvioUi.danger),
                const SizedBox(height:12),
                const Text('Could not load dashboard data',style:TextStyle(fontWeight:FontWeight.w800)),
                const SizedBox(height:12),
                FilledButton.icon(onPressed:refresh,icon:const Icon(Icons.refresh),label:const Text('Try again')),
              ]),
            ));
          }
          if(!snapshot.hasData) return const Center(child:CircularProgressIndicator());
          final x=snapshot.data!;
          return RefreshIndicator(
            onRefresh:refresh,
            child:ListView(
              physics:const AlwaysScrollableScrollPhysics(),
              padding:const EdgeInsets.fromLTRB(16,10,16,100),
              children:[
                _hero(context,x),
                const SizedBox(height:20),
                const _Section('Quick Actions'),
                _quickActions(context),
                const SizedBox(height:20),
                const _Section("Today's Performance"),
                _today(context,x),
                const SizedBox(height:14),
                _businessPosition(context,x),
                const SizedBox(height:20),
                const _Section('Financial Position'),
                _ownerSummary(context,x),
                const SizedBox(height:20),
                const _Section('Sales Performance'),
                _sevenDaySales(context,x),
                const SizedBox(height:12),
                const _Section('This Week vs Last Week'),
                _week(context,x),
                const SizedBox(height:20),
                const _Section('Business Overview'),
                _secondaryHighlights(context,x),
                const SizedBox(height:18),
                const _Section('Business Analytics'),
                _analytics(context,x),
                const SizedBox(height:12),
                _lowStock(context,x),
                const SizedBox(height:18),
                const _Section("Today's Activity"),
                _activityTable(context,x['todayActivity'] as List<Map<String,Object?>>,today:true),
                const SizedBox(height:18),
                const _Section('Recent Activity'),
                _activityTable(context,x['recent'] as List<Map<String,Object?>>,today:false),
                const SizedBox(height:18),
                const _Section('Top Customer Dues'),
                _dueList(context,x['topCustomers'] as List<Map<String,Object?>>,'balance'),
                const SizedBox(height:18),
                const _Section('Top Salesman Dues'),
                _dueList(context,x['topSalesmen'] as List<Map<String,Object?>>,'balance'),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _hero(BuildContext context,Map<String,dynamic> x)=>Container(
    padding:const EdgeInsets.fromLTRB(20,20,20,18),
    decoration:BoxDecoration(
      gradient:const LinearGradient(
        colors:[Color(0xFF101D36),Color(0xFF183B68),Color(0xFF245A83)],
        begin:Alignment.topLeft,end:Alignment.bottomRight,
      ),
      borderRadius:BorderRadius.circular(24),
      boxShadow:const [BoxShadow(color:Color(0x24101D36),blurRadius:24,offset:Offset(0,10))],
    ),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[
        const Expanded(child:Text('TODAY AT A GLANCE',style:TextStyle(
          color:Color(0xFFB8C8DD),fontSize:10,fontWeight:FontWeight.w900,letterSpacing:1.5,
        ))),
        Container(
          padding:const EdgeInsets.symmetric(horizontal:10,vertical:6),
          decoration:BoxDecoration(color:Colors.white.withValues(alpha:.10),borderRadius:BorderRadius.circular(30)),
          child:const Row(mainAxisSize:MainAxisSize.min,children:[
            Icon(Icons.circle,size:7,color:Color(0xFF55D6A5)),
            SizedBox(width:6),
            Text('OFFLINE READY',style:TextStyle(color:Colors.white,fontSize:9,fontWeight:FontWeight.w800,letterSpacing:.6)),
          ]),
        ),
      ]),
      const SizedBox(height:16),
      Text(DateFormat('EEEE, d MMMM yyyy').format(now),style:const TextStyle(
        color:Color(0xFFD6E2F0),fontSize:12,fontWeight:FontWeight.w600,
      )),
      const SizedBox(height:8),
      const Text('Net Sales',style:TextStyle(color:Color(0xFFB8C8DD),fontSize:13,fontWeight:FontWeight.w600)),
      const SizedBox(height:3),
      Text(_m(x['todaySales']),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(
        color:Colors.white,fontSize:31,fontWeight:FontWeight.w900,letterSpacing:-.8,
      )),
      const SizedBox(height:18),
      Container(height:1,color:Colors.white.withValues(alpha:.15)),
      const SizedBox(height:14),
      Row(children:[
        Expanded(child:_heroMetric('CASH RECEIVED',x['todayCash'],Icons.south_west_rounded)),
        Container(width:1,height:36,color:Colors.white.withValues(alpha:.18)),
        const SizedBox(width:14),
        Expanded(child:_heroMetric('EST. PROFIT',x['todayProfit'],Icons.trending_up_rounded)),
      ]),
    ]),
  );

  Widget _heroMetric(String label,dynamic value,IconData icon)=>Row(children:[
    Container(
      width:34,height:34,
      decoration:BoxDecoration(color:Colors.white.withValues(alpha:.12),borderRadius:BorderRadius.circular(11)),
      child:Icon(icon,color:const Color(0xFFBFE8E2),size:18),
    ),
    const SizedBox(width:9),
    Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(label,style:const TextStyle(color:Color(0xFFB8C8DD),fontSize:8,fontWeight:FontWeight.w900,letterSpacing:.7)),
      const SizedBox(height:3),
      Text(_m(value),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:14,fontWeight:FontWeight.w900)),
    ])),
  ]);

  Widget _quickActions(BuildContext context)=>GridView.count(
    crossAxisCount:3,
    shrinkWrap:true,
    padding:EdgeInsets.zero,
    physics:const NeverScrollableScrollPhysics(),
    mainAxisSpacing:9,
    crossAxisSpacing:9,
    childAspectRatio:1.28,
    children:[
      for(final t in <(IconData,String,AppPage,Widget)>[
        (Icons.add_shopping_cart_rounded,'New Sale',AppPage.saleInvoice,const SalesPage()),
        (Icons.inventory_2_rounded,'Products',AppPage.products,const ProductsPage()),
        (Icons.groups_rounded,'Customers',AppPage.customers,const PartyPage(type:PartyType.customer)),
        (Icons.receipt_long_rounded,'Expenses',AppPage.expenses,const ExpensesPage()),
        (Icons.analytics_rounded,'Reports',AppPage.reports,const ReportsPage()),
        (Icons.settings_rounded,'Settings',AppPage.safetyCenter,const SafetyCenterPage()),
      ])
        if(Permissions.canOpen(t.$3))
          _quickTile(context,t.$1,t.$2,t.$3,t.$4),
    ],
  );

  Widget _quickTile(BuildContext context,IconData icon,String label,AppPage page,Widget widget)=>Card(
    child:InkWell(
      borderRadius:BorderRadius.circular(17),
      onTap:()=>_go(page,widget),
      child:Padding(
        padding:const EdgeInsets.symmetric(horizontal:5,vertical:12),
        child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
          Container(
            width:39,height:39,
            decoration:BoxDecoration(color:const Color(0xFFEAF1FA),borderRadius:BorderRadius.circular(13)),
            child:Icon(icon,color:const Color(0xFF234D7D),size:20),
          ),
          const SizedBox(height:8),
          Text(label,maxLines:1,textAlign:TextAlign.center,overflow:TextOverflow.ellipsis,
            style:const TextStyle(fontSize:10,fontWeight:FontWeight.w800,color:Color(0xFF243247))),
        ]),
      ),
    ),
  );

  Widget _sevenDaySales(BuildContext context,Map<String,dynamic> x) {
    final days=(x['days'] as List<Map<String,dynamic>>);
    final max=days.fold<double>(0,(m,d)=>_d(d['sales'])>m?_d(d['sales']):m);
    return Card(
      elevation:0,
      color:Theme.of(context).colorScheme.surface,
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(22)),
      child:Padding(
        padding:const EdgeInsets.fromLTRB(16,16,16,14),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('7-day Sales',style:TextStyle(fontSize:17,fontWeight:FontWeight.w900)),
          const SizedBox(height:18),
          SizedBox(height:126,child:Row(
            crossAxisAlignment:CrossAxisAlignment.end,
            children:[
              for(var i=0;i<days.length;i++)
                Expanded(child:Padding(
                  padding:const EdgeInsets.symmetric(horizontal:4),
                  child:Column(mainAxisAlignment:MainAxisAlignment.end,children:[
                    Expanded(child:Align(
                      alignment:Alignment.bottomCenter,
                      child:FractionallySizedBox(
                        heightFactor:max==0?0.04:(_d(days[i]['sales'])/max).clamp(.04,1.0),
                        child:Container(
                          decoration:BoxDecoration(
                            color:i==days.length-1?const Color(0xFF2478B8):const Color(0xFFD7E7F7),
                            borderRadius:BorderRadius.circular(9),
                          ),
                        ),
                      ),
                    )),
                    const SizedBox(height:8),
                    Text(days[i]['label'].toString(),
                      style:TextStyle(fontSize:10,color:Theme.of(context).colorScheme.onSurfaceVariant)),
                  ]),
                )),
            ],
          )),
        ]),
      ),
    );
  }

  Widget _ownerSummary(BuildContext context,Map<String,dynamic> x)=>GridView.count(
    crossAxisCount:2,
    shrinkWrap:true,
    padding:EdgeInsets.zero,
    physics:const NeverScrollableScrollPhysics(),
    mainAxisSpacing:9,
    crossAxisSpacing:9,
    childAspectRatio:1.58,
    children:[
      _kpi(context,'My Cash',x['cash'],Icons.payments_rounded),
      _kpi(context,'Owed To Me',x['owedToMe'],Icons.handshake_rounded),
      _kpi(context,'Customer Receivable',x['receivable'],Icons.groups_rounded),
      _kpi(context,'Salesman Loans',x['salesmanLoans'],Icons.badge_rounded),
      _kpi(context,'Net Business Worth',x['position'],Icons.account_balance_rounded),
      _kpi(context,'I Owe',x['payable'],Icons.call_made_rounded),
    ],
  );

  Widget _secondaryHighlights(BuildContext context,Map<String,dynamic> x)=>GridView.count(
    crossAxisCount:2,
    shrinkWrap:true,
    padding:EdgeInsets.zero,
    physics:const NeverScrollableScrollPhysics(),
    mainAxisSpacing:8,
    crossAxisSpacing:8,
    childAspectRatio:1.7,
    children:[
      _kpi(context,'Total Net Sales',x['sales'],Icons.point_of_sale_rounded),
      _kpi(context,'Discounts',x['discounts'],Icons.discount_outlined),
      _kpi(context,'Expenses',x['expenses'],Icons.receipt_long_outlined),
      _kpi(context,'Customer Receivable',x['receivable'],Icons.groups_outlined),
      _kpi(context,'Salesman Loans',x['salesmanLoans'],Icons.badge_outlined),
    ],
  );

  Widget _businessPosition(BuildContext context,Map<String,dynamic> x)=>Container(
    padding:const EdgeInsets.all(18),
    decoration:BoxDecoration(
      gradient:const LinearGradient(colors:[Color(0xFFECFDF5),Color(0xFFF0FDFA)],begin:Alignment.topLeft,end:Alignment.bottomRight),
      borderRadius:BorderRadius.circular(20),border:Border.all(color:const Color(0xFF99F6E4)),
    ),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[
        const Icon(Icons.account_balance_rounded,color:Color(0xFF0F766E),size:20),const SizedBox(width:8),
        const Expanded(child:Text('Business Position',style:TextStyle(fontSize:15,fontWeight:FontWeight.w900,color:Color(0xFF134E4A)))),
        Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),
          decoration:BoxDecoration(color:const Color(0xFFD1FAE5),borderRadius:BorderRadius.circular(30)),
          child:const Text('OVERVIEW',style:TextStyle(fontSize:9,fontWeight:FontWeight.w900,color:Color(0xFF0F766E)))),
      ]),
      const SizedBox(height:10),
      Text(_m(x['position']),style:TextStyle(fontSize:29,fontWeight:FontWeight.w900,letterSpacing:-.6,
        color:_d(x['position'])>=0?const Color(0xFF047857):QamvioUi.danger)),
      const SizedBox(height:5),
      const Text('Receivables + stock + cash − payables − owner capital',style:TextStyle(fontSize:10,color:Color(0xFF475569))),
    ]),
  );

  Widget _today(BuildContext context,Map<String,dynamic> x)=>GridView.count(
    crossAxisCount:2,
    shrinkWrap:true,
    padding:EdgeInsets.zero,
    physics:const NeverScrollableScrollPhysics(),
    mainAxisSpacing:8,
    crossAxisSpacing:8,
    childAspectRatio:1.7,
    children:[
      _kpi(context,'Net Sales',x['todaySales'],Icons.shopping_cart_checkout_rounded),
      _kpi(context,'Cash Received',x['todayCash'],Icons.payments_rounded),
      _kpi(context,'Expenses',x['todayExpenses'],Icons.receipt_long_rounded),
      _kpi(context,'Est. Net Profit',x['todayProfit'],Icons.trending_up_rounded),
    ],
  );

  Widget _week(BuildContext context,Map<String,dynamic> x)=>Card(
    child:Padding(
      padding:const EdgeInsets.all(14),
      child:Column(
        children:[
          _compare('Sales',_d(x['weekSales']),_d(x['prevSales'])),
          const Divider(height:22),
          _compare('Profit',_d(x['weekProfit']),_d(x['prevProfit'])),
        ],
      ),
    ),
  );

  Widget _compare(String label,double current,double previous) {
    final pct=previous==0?(current==0?0:100):((current-previous)/previous*100);
    return Row(
      children:[
        Expanded(child:Text(label,style:const TextStyle(fontWeight:FontWeight.w900))),
        Column(crossAxisAlignment:CrossAxisAlignment.end,children:[
          Text('This week  ${_m(current)}',style:const TextStyle(fontWeight:FontWeight.w800)),
          Text('Last week  ${_m(previous)}',style:const TextStyle(fontSize:11,color:Color(0xFF64748B))),
        ]),
        const SizedBox(width:12),
        Text(
          '${pct>=0?'+':''}${pct.toStringAsFixed(1)}%',
          style:TextStyle(fontWeight:FontWeight.w900,color:pct>=0?QamvioUi.success:QamvioUi.danger),
        ),
      ],
    );
  }

  Widget _analytics(BuildContext context,Map<String,dynamic> x)=>Column(
    children:[
      _barCard(
        context,
        '7-day Sales & Profit Trend',
        [
          for(final d in (x['days'] as List<Map<String,dynamic>>))
            _BarItem(d['label'].toString(),_d(d['sales']),_d(d['profit'])),
        ],
        secondLabel:'Profit',
      ),
      const SizedBox(height:8),
      _singleBarCard(
        context,
        'Expense Mix',
        [
          for(final e in (x['expenseMix'] as List<Map<String,Object?>>))
            _OneBar(e['category'].toString(),_d(e['amount'])),
        ],
      ),
      const SizedBox(height:8),
      _singleBarCard(
        context,
        'Top Selling Products',
        [
          for(final e in (x['topProducts'] as List<Map<String,Object?>>))
            _OneBar(e['name'].toString(),_d(e['qty'])),
        ],
      ),
      const SizedBox(height:8),
      _singleBarCard(
        context,
        'Accounts Position',
        [
          _OneBar('Customer Receivable',_d(x['receivable'])),
          _OneBar('Supplier Payable',_d(x['payable'])),
          _OneBar('Salesman Outstanding',_d(x['salesmanLoans'])),
        ],
        onTap:showDebtBreakdown,
      ),
    ],
  );

  Widget _lowStock(BuildContext context,Map<String,dynamic> x) {
    final rows=x['lowStock'] as List<Map<String,Object?>>;
    return Container(
      padding:const EdgeInsets.all(14),
      decoration:BoxDecoration(
        color:rows.isEmpty?const Color(0xFFECFDF5):const Color(0xFFFFF7ED),
        borderRadius:BorderRadius.circular(14),
        border:Border.all(color:rows.isEmpty?const Color(0xFF86EFAC):const Color(0xFFFDBA74)),
      ),
      child:Column(
        crossAxisAlignment:CrossAxisAlignment.start,
        children:[
          Text(
            rows.isEmpty?'✓ Low Stock Alert — All Good':'⚠ Low Stock Alert',
            style:TextStyle(
              fontWeight:FontWeight.w900,
              color:rows.isEmpty?const Color(0xFF166534):const Color(0xFF9A3412),
            ),
          ),
          if(rows.isNotEmpty) ...[
            const SizedBox(height:8),
            for(final r in rows)
              Padding(
                padding:const EdgeInsets.only(bottom:4),
                child:Row(
                  children:[
                    Expanded(child:Text(r['name'].toString())),
                    Text('Stock ${_m(r['stock'])} / Reorder ${_m(r['reorder_level'])}',style:const TextStyle(fontWeight:FontWeight.w800)),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _activityTable(BuildContext context,List<Map<String,Object?>> rows,{required bool today})=>Card(
    child:rows.isEmpty
      ?const Padding(
        padding:EdgeInsets.all(18),
        child:Text('No activity found.'),
      )
      :Column(
        children:[
          for(var i=0;i<rows.length;i++) ...[
            ListTile(
              dense:true,
              leading:Icon(today?Icons.receipt_long_rounded:_activityIcon(rows[i]['type']?.toString()??'')),
              title:Text(
                rows[i]['label']?.toString()??'',
                style:const TextStyle(fontWeight:FontWeight.w800),
              ),
              subtitle:Text(rows[i]['date']?.toString()??rows[i]['created_at']?.toString()??''),
              trailing:Text(_m(rows[i]['amount']),style:const TextStyle(fontWeight:FontWeight.w900)),
            ),
            if(i<rows.length-1) const Divider(),
          ],
        ],
      ),
  );

  IconData _activityIcon(String type)=>switch(type){
    'Sale'=>Icons.point_of_sale_rounded,
    'Purchase'=>Icons.shopping_cart_checkout_rounded,
    'Expense'=>Icons.receipt_long_rounded,
    _=>Icons.history_rounded,
  };

  Widget _dueList(BuildContext context,List<Map<String,Object?>> rows,String valueKey)=>Card(
    child:rows.isEmpty
      ?const Padding(padding:EdgeInsets.all(18),child:Text('No outstanding dues.'))
      :Column(
        children:[
          for(var i=0;i<rows.length;i++) ...[
            ListTile(
              dense:true,
              title:Text(rows[i]['name']?.toString()??'',style:const TextStyle(fontWeight:FontWeight.w800)),
              trailing:Text(_m(rows[i][valueKey]),style:const TextStyle(fontWeight:FontWeight.w900,color:QamvioUi.danger)),
            ),
            if(i<rows.length-1) const Divider(),
          ],
        ],
      ),
  );

  Widget _kpi(BuildContext context,String label,dynamic value,IconData icon)=>Card(
    child:Padding(
      padding:const EdgeInsets.fromLTRB(13,14,13,13),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[
        Row(children:[
          Container(
            width:34,height:34,
            decoration:BoxDecoration(color:const Color(0xFFEAF1FA),borderRadius:BorderRadius.circular(11)),
            child:Icon(icon,size:18,color:const Color(0xFF234D7D)),
          ),
          const Spacer(),
          const Icon(Icons.more_horiz_rounded,size:18,color:Color(0xFF98A2B3)),
        ]),
        const SizedBox(height:12),
        Text(_m(value),maxLines:1,overflow:TextOverflow.ellipsis,
          style:Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight:FontWeight.w900,letterSpacing:-.5,color:const Color(0xFF172B45))),
        const SizedBox(height:4),
        Text(label,maxLines:2,overflow:TextOverflow.ellipsis,
          style:Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight:FontWeight.w700,color:const Color(0xFF66758A))),
      ]),
    ),
  );

  Widget _barCard(BuildContext context,String title,List<_BarItem> rows,{String secondLabel='Second'}) {
    final max=rows.fold<double>(0,(m,x)=>[m,x.a.abs(),x.b.abs()].reduce((a,b)=>a>b?a:b));
    return Card(
      child:Padding(
        padding:const EdgeInsets.all(14),
        child:Column(
          crossAxisAlignment:CrossAxisAlignment.start,
          children:[
            Text(title,style:const TextStyle(fontWeight:FontWeight.w900)),
            const SizedBox(height:10),
            for(final r in rows)
              Padding(
                padding:const EdgeInsets.only(bottom:7),
                child:Row(
                  children:[
                    SizedBox(width:38,child:Text(r.label,style:const TextStyle(fontSize:10))),
                    Expanded(
                      child:Column(
                        children:[
                          LinearProgressIndicator(value:max==0?0:r.a.abs()/max,minHeight:7,borderRadius:BorderRadius.circular(8)),
                          const SizedBox(height:3),
                          LinearProgressIndicator(value:max==0?0:r.b.abs()/max,minHeight:4,borderRadius:BorderRadius.circular(8)),
                        ],
                      ),
                    ),
                    const SizedBox(width:7),
                    SizedBox(width:68,child:Text(_m(r.a),textAlign:TextAlign.end,style:const TextStyle(fontSize:9))),
                  ],
                ),
              ),
            Text('Primary = Sales • Secondary = $secondLabel',style:const TextStyle(fontSize:9,color:Color(0xFF64748B))),
          ],
        ),
      ),
    );
  }

  Widget _singleBarCard(BuildContext context,String title,List<_OneBar> rows,{VoidCallback? onTap}) {
    final max=rows.fold<double>(0,(m,x)=>x.value.abs()>m?x.value.abs():m);
    return Card(
      child:InkWell(
        onTap:onTap,
        borderRadius:BorderRadius.circular(18),
        child:Padding(
          padding:const EdgeInsets.all(14),
          child:Column(
            crossAxisAlignment:CrossAxisAlignment.start,
            children:[
              Row(children:[
                Expanded(child:Text(title,style:const TextStyle(fontWeight:FontWeight.w900))),
                if(onTap!=null) const Icon(Icons.open_in_new_rounded,size:16,color:Color(0xFF64748B)),
              ]),
            const SizedBox(height:10),
            if(rows.isEmpty)
              const Text('No data.')
            else
              for(final r in rows)
                Padding(
                  padding:const EdgeInsets.only(bottom:8),
                  child:Row(
                    children:[
                      SizedBox(
                        width:115,
                        child:Text(r.label,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:10)),
                      ),
                      Expanded(
                        child:LinearProgressIndicator(
                          value:max==0?0:r.value.abs()/max,
                          minHeight:7,
                          borderRadius:BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(width:7),
                      SizedBox(width:62,child:Text(_m(r.value),textAlign:TextAlign.end,style:const TextStyle(fontSize:9))),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarItem {
  final String label;
  final double a;
  final double b;
  const _BarItem(this.label,this.a,this.b);
}

class _OneBar {
  final String label;
  final double value;
  const _OneBar(this.label,this.value);
}

class _Section extends StatelessWidget {
  final String text;
  const _Section(this.text);

  @override
  Widget build(BuildContext context)=>Padding(
    padding:const EdgeInsets.only(top:4,bottom:8),
    child:Row(children:[
      Container(width:4,height:19,decoration:BoxDecoration(color:QamvioUi.brand,borderRadius:BorderRadius.circular(4))),
      const SizedBox(width:9),
      Text(text,style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.w900)),
    ]),
  );
}

class V15NavigationDrawer extends StatefulWidget {
  final Future<void> Function(AppPage,Widget) onNavigate;
  final AppStrings strings;
  const V15NavigationDrawer({required this.onNavigate,required this.strings,super.key});
  @override State<V15NavigationDrawer> createState()=>_V15NavigationDrawerState();
}

class _V15NavigationDrawerState extends State<V15NavigationDrawer> {
  String? expandedGroup;
  bool isFuelBusiness=false;
  @override void initState(){super.initState();_loadBusinessType();}

  Future<void> _loadBusinessType() async {
    try {
      final db=await AppDatabase.instance.database;
      final rows=await db.query('settings',columns:['value'],where:'key=?',whereArgs:['business_type'],limit:1);
      final value=rows.isEmpty?'':rows.first['value']?.toString().toLowerCase().trim()??'';
      final fuel=value.contains('fuel')||value.contains('oil')||value.contains('petrol')||value.contains('gas station');
      if(mounted)setState(()=>isFuelBusiness=fuel);
    } catch (_) {if(mounted)setState(()=>isFuelBusiness=false);}
  }

  @override Widget build(BuildContext context) {
    final user=LocalAuthService.instance.current;
    final items=<({AppPage page,String label,IconData icon,Widget widget})>[
      (page:AppPage.saleInvoice,label:'New Sale / Sales Report',icon:Icons.point_of_sale_rounded,widget:const SalesPage()),
      (page:AppPage.paymentHub,label:'QAMVIO Pay (Test)',icon:Icons.account_balance_wallet_rounded,widget:const PaymentHubPage()),
      (page:AppPage.fuelPump,label:'Fuel / Oil Pump',icon:Icons.local_gas_station_rounded,widget:const FuelPage()),
      (page:AppPage.discounts,label:'Discount Report',icon:Icons.discount_rounded,widget:const DiscountReportPage()),
      (page:AppPage.customers,label:'Customers',icon:Icons.groups_rounded,widget:const PartyPage(type:PartyType.customer)),
      (page:AppPage.customerLoans,label:'Customer Loans',icon:Icons.person_add_alt_1_rounded,widget:const CustomerLoansV15Page()),
      (page:AppPage.customerStatement,label:'Customer Statement',icon:Icons.receipt_long_rounded,widget:const CustomerStatementPage()),
      (page:AppPage.salesmen,label:'Salesmen',icon:Icons.badge_rounded,widget:const SalesmenPage()),
      (page:AppPage.salesmanLoans,label:'Salesman Loans',icon:Icons.credit_score_rounded,widget:const SalesmanLoansV15Page()),
      (page:AppPage.salesmanStatement,label:'Salesman Statement',icon:Icons.assignment_ind_rounded,widget:const SalesmanStatementPage()),
      (page:AppPage.purchases,label:'Purchases',icon:Icons.shopping_cart_checkout_rounded,widget:const PurchasesPage()),
      (page:AppPage.suppliers,label:'Suppliers',icon:Icons.local_shipping_rounded,widget:const PartyPage(type:PartyType.supplier)),
      (page:AppPage.supplierStatement,label:'Supplier Statement',icon:Icons.description_rounded,widget:const SupplierStatementPage()),
      (page:AppPage.stock,label:'Stock',icon:Icons.inventory_2_rounded,widget:const StockPage()),
      (page:AppPage.stockLedger,label:'Stock Ledger',icon:Icons.format_list_numbered_rounded,widget:const StockLedgerPage()),
      (page:AppPage.products,label:'Products',icon:Icons.widgets_rounded,widget:const ProductsPage()),
      (page:AppPage.expenses,label:'Expenses',icon:Icons.receipt_long_rounded,widget:const ExpensesPage()),
      (page:AppPage.cashBook,label:'Cash Book',icon:Icons.menu_book_rounded,widget:const CashBookPage()),
      (page:AppPage.dailyClosing,label:'Daily Closing',icon:Icons.event_available_rounded,widget:const DailyClosingPage()),
      (page:AppPage.capital,label:'Owner / Partner Money',icon:Icons.account_balance_rounded,widget:const CapitalPage()),
      (page:AppPage.reports,label:'Reports',icon:Icons.analytics_rounded,widget:const ReportsPage()),
      (page:AppPage.userManagement,label:'Users',icon:Icons.manage_accounts_rounded,widget:const UsersPage()),
      (page:AppPage.backup,label:'Backup / Restore',icon:Icons.cloud_sync_rounded,widget:const CloudPage()),
      (page:AppPage.recycleBin,label:'Recycle Bin',icon:Icons.recycling_rounded,widget:const RecycleBinPage()),
      (page:AppPage.deleteEntry,label:'Delete Entry',icon:Icons.delete_sweep_rounded,widget:const DeleteEntryPage()),
      (page:AppPage.safetyCenter,label:'Safety Center',icon:Icons.settings_rounded,widget:const SafetyCenterPage()),
    ];
    final groups=<({String title,List<AppPage> pages})>[
      (title:'SALES',pages:[AppPage.saleInvoice,AppPage.fuelPump,AppPage.discounts,AppPage.customers,AppPage.customerLoans,AppPage.customerStatement,AppPage.salesmen,AppPage.salesmanLoans,AppPage.salesmanStatement]),
      (title:'PURCHASES',pages:[AppPage.purchases,AppPage.suppliers,AppPage.supplierStatement,AppPage.stock,AppPage.stockLedger,AppPage.products]),
      (title:'MONEY',pages:[AppPage.expenses,AppPage.cashBook,AppPage.dailyClosing,AppPage.capital,AppPage.paymentHub]),
      (title:'REPORTS',pages:[AppPage.reports]),
      (title:'SETTINGS',pages:[AppPage.userManagement,AppPage.backup,AppPage.recycleBin,AppPage.deleteEntry,AppPage.safetyCenter]),
    ];
    bool visible(({AppPage page,String label,IconData icon,Widget widget}) item)=>
      Permissions.canOpen(item.page)&&(item.page!=AppPage.fuelPump||isFuelBusiness);

    return Drawer(
      backgroundColor:const Color(0xFF111827),
      child:SafeArea(child:ListView(
        padding:const EdgeInsets.fromLTRB(10,8,10,20),
        children:[
          const Padding(
            padding:EdgeInsets.fromLTRB(10,8,10,12),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text('QAMVIO POS',style:TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.w900)),
              SizedBox(height:3),
              Text('Offline Point of Sale & Business Management',style:TextStyle(color:Color(0xFF94A3B8),fontSize:10)),
            ]),
          ),
          Container(
            margin:const EdgeInsets.symmetric(horizontal:4),
            padding:const EdgeInsets.fromLTRB(12,6,4,6),
            decoration:BoxDecoration(color:const Color(0xFF1F2937),borderRadius:BorderRadius.circular(9),border:Border.all(color:const Color(0xFF334155))),
            child:Row(children:[
              Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text(user?.loginId??'—',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:Colors.white,fontSize:13,fontWeight:FontWeight.w800)),
                Text(user?.role.label??'—',style:const TextStyle(color:Color(0xFFCBD5E1),fontSize:10)),
              ])),
              const Icon(Icons.verified_user_outlined,color:Color(0xFFCBD5E1),size:19),
              const SizedBox(width:10),
            ]),
          ),
          const SizedBox(height:8),
          _navButton(context,'Dashboard',Icons.dashboard_rounded,true,()=>Navigator.pop(context)),
          for(final group in groups) ...[
            if(group.pages.any((page)=>items.any((item)=>item.page==page&&visible(item))))
              Padding(
                padding:const EdgeInsets.only(top:8),
                child:Material(
                  color:const Color(0xFF1F2937),borderRadius:BorderRadius.circular(9),
                  child:ListTile(
                    dense:true,
                    leading:Icon(switch(group.title){
                      'SALES'=>Icons.point_of_sale_rounded,
                      'PURCHASES'=>Icons.shopping_cart_checkout_rounded,
                      'MONEY'=>Icons.account_balance_wallet_rounded,
                      'REPORTS'=>Icons.analytics_rounded,
                      _=>Icons.settings_rounded,
                    },color:const Color(0xFFCBD5E1),size:19),
                    title:Text(group.title,style:const TextStyle(color:Colors.white,fontSize:12,fontWeight:FontWeight.w900,letterSpacing:1)),
                    trailing:Icon(expandedGroup==group.title?Icons.expand_less_rounded:Icons.expand_more_rounded,color:const Color(0xFFCBD5E1)),
                    onTap:()=>setState(()=>expandedGroup=expandedGroup==group.title?null:group.title),
                  ),
                ),
              ),
            if(expandedGroup==group.title)
              for(final item in items)
                if(group.pages.contains(item.page)&&visible(item))
                  _navButton(context,item.label,item.icon,false,(){
                    Navigator.pop(context);widget.onNavigate(item.page,item.widget);
                  }),
          ],
          const SizedBox(height:14),
          const Divider(color:Color(0xFF334155)),
          _navButton(context,'About QAMVIO POS',Icons.info_outline_rounded,false,(){
            Navigator.pop(context);
            showPosAbout(context);
          }),
          _navButton(context,'Login / Logout',Icons.logout_rounded,false,() async {
            Navigator.pop(context);
            try {await CloudBackupService.instance.prepareBackupFile();} catch (_) {}
            await LocalAuthService.instance.logout();
          }),
        ],
      )),
    );
  }

  Widget _navButton(BuildContext context,String label,IconData icon,bool active,VoidCallback onTap)=>
    Padding(
      padding:const EdgeInsets.only(bottom:2),
      child:ListTile(
        dense:true,minLeadingWidth:24,selected:active,selectedTileColor:const Color(0xFF1F2937),
        shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(7)),
        leading:Icon(icon,size:18,color:active?const Color(0xFF818CF8):const Color(0xFFCBD5E1)),
        title:Text(label,style:TextStyle(color:Colors.white,fontSize:12,fontWeight:active?FontWeight.w800:FontWeight.w600)),
        onTap:onTap,
      ),
    );
}
