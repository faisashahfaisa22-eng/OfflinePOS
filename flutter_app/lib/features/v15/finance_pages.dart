import 'package:qamvio_pos/core/localization/print_locale.dart';
import 'package:qamvio_pos/core/localization/pashto.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/database/app_database.dart';
import '../../core/ui/qamvio_ui.dart';

double _n(dynamic v)=>v is num?v.toDouble():double.tryParse(v?.toString()??'')??0;
String _money(dynamic v)=>QamvioUi.money(v);
String _day(DateTime d)=>DateFormat('yyyy-MM-dd').format(d);

class CapitalPage extends StatefulWidget {
  const CapitalPage({super.key});

  @override
  State<CapitalPage> createState()=>_CapitalPageState();
}

class _CapitalPageState extends State<CapitalPage> {
  List<Map<String,Object?>> rows=const [];
  bool loading=true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final db=await AppDatabase.instance.database;
    final r=await db.query('capital',orderBy:'business_date DESC, created_at DESC');
    if(!mounted) return;
    setState(() {
      rows=r;
      loading=false;
    });
  }

  Future<void> add([Map<String,Object?>? existing]) async {
    final name=TextEditingController(text:existing?['name']?.toString()??'');
    final amount=TextEditingController(text:existing==null?'':_money(existing['amount']));
    final note=TextEditingController(text:existing?['note']?.toString()??'');
    DateTime date=DateTime.tryParse(existing?['business_date']?.toString()??'')??DateTime.now();
    final ok=await showDialog<bool>(
      context:context,
      builder:(ctx)=>StatefulBuilder(
        builder:(ctx,setLocal)=>AlertDialog(
          title:Text(existing==null?posText('Owner / Partner Money'):posText('Edit Owner / Partner Money')),
          content:SingleChildScrollView(
            child:Column(
              mainAxisSize:MainAxisSize.min,
              children:[
                ListTile(
                  contentPadding:EdgeInsets.zero,
                  leading:const Icon(Icons.event_outlined),
                  title:Text(posText('Date')),
                  subtitle:Text(_day(date)),
                  trailing:const Icon(Icons.edit_calendar_outlined),
                  onTap:() async {
                    final picked=await showDatePicker(
                      context:ctx,
                      firstDate:DateTime(2000),
                      lastDate:DateTime(2100),
                      initialDate:date,
                    );
                    if(picked!=null) setLocal(()=>date=picked);
                  },
                ),
                TextField(controller:name,decoration:InputDecoration(labelText:posText('Person / Partner'))),
                const SizedBox(height:10),
                TextField(
                  controller:amount,
                  keyboardType:const TextInputType.numberWithOptions(decimal:true),
                  decoration:InputDecoration(labelText:posText('Amount')),
                ),
                const SizedBox(height:10),
                TextField(controller:note,decoration:InputDecoration(labelText:posText('Note'))),
              ],
            ),
          ),
          actions:[
            TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(posText('Cancel'))),
            FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(posText('Save'))),
          ],
        ),
      ),
    );
    if(ok==true) {
      final value=double.tryParse(amount.text.trim())??0;
      if(value>0) {
        await AppDatabase.instance.saveCapital(
          id:existing?['id']?.toString()??DateTime.now().microsecondsSinceEpoch.toString(),
          name:name.text.trim().isEmpty?'Owner / Partner':name.text.trim(),
          amount:value,
          note:note.text.trim(),
          businessDate:date,
        );
        await load();
      }
    }
    name.dispose();
    amount.dispose();
    note.dispose();
  }

  Future<void> remove(Map<String,Object?> x) async {
    final ok=await showDialog<bool>(
      context:context,
      builder:(ctx)=>AlertDialog(
        title:Text(posText('Delete Owner / Partner Money?')),
        content:Text(posText('Move this entry to Recycle Bin?')),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(posText('Cancel'))),
          FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(posText('Delete'))),
        ],
      ),
    )??false;
    if(ok) {
      await AppDatabase.instance.softDeleteById('capital',x['id'].toString());
      await load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final total=rows.fold<double>(0,(a,x)=>a+_n(x['amount']));
    return Scaffold(
      appBar:AppBar(title:Text(posText('Owner / Partner Money'))),
      floatingActionButton:FloatingActionButton.extended(
        onPressed:add,
        icon:const Icon(Icons.add),
        label:Text(posText('Add Money')),
      ),
      body:loading
        ?const Center(child:CircularProgressIndicator())
        :ListView(
          padding:QamvioUi.pagePadding,
          children:[
            QamvioPageIntro(
              title:posText('Owner / Partner Money'),
              subtitle:posText('Capital introduced by owner or partners.'),
              icon:Icons.account_balance_rounded,
              trailing:Text(
                _money(total),
                style:const TextStyle(color:Colors.white,fontSize:18,fontWeight:FontWeight.w900),
              ),
            ),
            const SizedBox(height:16),
            Card(
              child:SingleChildScrollView(
                scrollDirection:Axis.horizontal,
                child:DataTable(
                  columns:[
                    DataColumn(label:Text(posText('Date'))),
                    DataColumn(label:Text(posText('Person / Partner'))),
                    DataColumn(label:Text(posText('Amount')),numeric:true),
                    DataColumn(label:Text(posText('Note'))),
                    DataColumn(label:Text('')),
                  ],
                  rows:[
                    for(final x in rows)
                      DataRow(cells:[
                        DataCell(Text(x['business_date'].toString())),
                        DataCell(Text(x['name'].toString())),
                        DataCell(Text(_money(x['amount']))),
                        DataCell(Text(x['note']?.toString()??'')),
                        DataCell(Row(
                          mainAxisSize:MainAxisSize.min,
                          children:[
                            IconButton(onPressed:()=>add(x),icon:const Icon(Icons.edit_outlined)),
                            IconButton(onPressed:()=>remove(x),icon:const Icon(Icons.delete_outline_rounded)),
                          ],
                        )),
                      ]),
                  ],
                ),
              ),
            ),
          ],
        ),
    );
  }
}

class DailyClosingPage extends StatefulWidget {
  const DailyClosingPage({super.key});

  @override
  State<DailyClosingPage> createState()=>_DailyClosingPageState();
}

class _DailyClosingPageState extends State<DailyClosingPage> {
  DateTime date=DateTime.now();
  late Future<Map<String,dynamic>> future;

  @override
  void initState() {
    super.initState();
    future=_load();
  }

  Future<Map<String,dynamic>> _load() async {
    final db=await AppDatabase.instance.database;
    final d=_day(date);
    Future<double> one(String sql,[List<Object?> args=const []]) async {
      final r=await db.rawQuery(sql,args);
      return r.isEmpty?0:_n(r.first.values.first);
    }
    final gross=await one('SELECT COALESCE(SUM(subtotal),0) FROM sales WHERE business_date=?',[d]);
    final discount=await one('SELECT COALESCE(SUM(discount),0) FROM sales WHERE business_date=?',[d]);
    final net=await one('SELECT COALESCE(SUM(total),0) FROM sales WHERE business_date=?',[d]);
    final received=await one('SELECT COALESCE(SUM(paid),0) FROM sales WHERE business_date=?',[d]);
    final due=await one('SELECT COALESCE(SUM(due),0) FROM sales WHERE business_date=?',[d]);
    final recovery=await one('SELECT COALESCE(SUM(recovery),0) FROM sales WHERE business_date=?',[d]);
    final saleExpenses=await one('SELECT COALESCE(SUM(oil+other),0) FROM sales WHERE business_date=?',[d]);
    final expenses=await one(
      "SELECT COALESCE(SUM(amount),0) FROM expenses "
      "WHERE COALESCE(business_date,substr(created_at,1,10))=?",
      [d],
    );
    final expenseBreakdown=await db.rawQuery(
      "SELECT COALESCE(category,'Other') category,SUM(amount) amount FROM expenses "
      "WHERE COALESCE(business_date,substr(created_at,1,10))=? "
      "GROUP BY category ORDER BY amount DESC",
      [d],
    );
    final saleOil=await one('SELECT COALESCE(SUM(oil),0) FROM sales WHERE business_date=?',[d]);
    final saleOther=await one('SELECT COALESCE(SUM(other),0) FROM sales WHERE business_date=?',[d]);
    final expenseRows=<Map<String,Object?>>[...expenseBreakdown];
    if(saleOil>0) expenseRows.add({'category':posText('Oil (Sales)'),'amount':saleOil});
    if(saleOther>0) expenseRows.add({'category':posText('Extra / Other (Sales)'),'amount':saleOther});
    final cogs=await one(
      'SELECT COALESCE(SUM(si.qty*COALESCE(si.cost,0)),0) '
      'FROM sale_items si JOIN sales s ON s.id=si.sale_id WHERE s.business_date=?',
      [d],
    );
    final qty=await one(
      'SELECT COALESCE(SUM(si.qty),0) FROM sale_items si '
      'JOIN sales s ON s.id=si.sale_id WHERE s.business_date=?',
      [d],
    );
    final count=(await db.rawQuery('SELECT COUNT(*) c FROM sales WHERE business_date=?',[d])).first['c'] as int? ?? 0;
    final invoices=await db.rawQuery(
      'SELECT s.*,c.name customer_name,sm.name salesman_name FROM sales s '
      'LEFT JOIN customers c ON c.id=s.customer_id '
      'LEFT JOIN salesmen sm ON sm.id=s.salesman_id '
      'WHERE s.business_date=? ORDER BY s.created_at',
      [d],
    );
    final salesman=await db.rawQuery(
      'SELECT sm.name,COUNT(s.id) invoices,COALESCE(SUM(s.total),0) sales,'
      'COALESCE(SUM(s.paid),0) received,COALESCE(SUM(s.due),0) due,'
      'COALESCE(SUM(s.recovery),0) recovery '
      'FROM sales s LEFT JOIN salesmen sm ON sm.id=s.salesman_id '
      'WHERE s.business_date=? GROUP BY s.salesman_id,sm.name ORDER BY sales DESC',
      [d],
    );
    final grossProfit=net-cogs;
    final totalExpenses=expenses+saleExpenses;
    return {
      'gross':gross,
      'discount':discount,
      'net':net,
      'received':received,
      'due':due,
      'recovery':recovery,
      'expenses':totalExpenses,
      'cogs':cogs,
      'grossProfit':grossProfit,
      'profit':grossProfit-totalExpenses,
      'qty':qty,
      'count':count,
      'invoices':invoices,
      'salesman':salesman,
      'expenseBreakdown':expenseRows,
    };
  }

  Future<void> chooseDate() async {
    final picked=await showDatePicker(
      context:context,
      firstDate:DateTime(2000),
      lastDate:DateTime(2100),
      initialDate:date,
    );
    if(picked!=null) {
      setState(() {
        date=picked;
        future=_load();
      });
    }
  }

  Future<void> printClosing() async {
    final x=await future;
    final doc=pw.Document();
    doc.addPage(
      pw.MultiPage(
        theme: await receiptTheme(),
        textDirection: usePashto ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        pageFormat:PdfPageFormat.a4,
        build:(ctx)=>[
          pw.Text(posText('QAMVIO POS — Daily Closing'),style:pw.TextStyle(fontSize:20,fontWeight:pw.FontWeight.bold)),
          pw.Text(posText('Date: @0', [_day(date)])),
          pw.SizedBox(height:10),
          pw.TableHelper.fromTextArray(
            headers:[posText('Description'),posText('Amount')],
            data:[
              [posText('Gross Sales'),_money(x['gross'])],
              [posText('Discount'),_money(x['discount'])],
              [posText('Net Sales'),_money(x['net'])],
              [posText('Cash Received'),_money(x['received'])],
              [posText('Due Created'),_money(x['due'])],
              [posText('Recovery'),_money(x['recovery'])],
              [posText('Total Expenses'),_money(x['expenses'])],
              [posText('COGS'),_money(x['cogs'])],
              [posText('Gross Profit'),_money(x['grossProfit'])],
              [posText('Net Profit / Loss'),_money(x['profit'])],
            ],
          ),
          pw.SizedBox(height:12),
          pw.Text(posText('Expense Breakdown'),style:pw.TextStyle(fontWeight:pw.FontWeight.bold)),
          pw.TableHelper.fromTextArray(
            headers:[posText('Category'),posText('Amount')],
            data:[
              for(final r in (x['expenseBreakdown'] as List<Map<String,Object?>>))
                [posText(r['category'].toString()),_money(r['amount'])],
            ],
          ),
        ],
      ),
    );
    await Printing.layoutPdf(name:'QAMVIO-daily-closing-${_day(date)}.pdf',onLayout:(_)=>doc.save());
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(
      title:Text(posText('Daily Closing')),
      actions:[
        TextButton.icon(
          onPressed:chooseDate,
          icon:const Icon(Icons.calendar_month_outlined),
          label:Text(_day(date)),
        ),
        IconButton(
          tooltip:posText('Print Closing'),
          onPressed:printClosing,
          icon:const Icon(Icons.print_outlined),
        ),
      ],
    ),
    body:FutureBuilder<Map<String,dynamic>>(
      future:future,
      builder:(context,snapshot) {
        if(!snapshot.hasData) return const Center(child:CircularProgressIndicator());
        final x=snapshot.data!;
        final profit=_n(x['profit']);
        return ListView(
          padding:QamvioUi.pagePadding,
          children:[
            Container(
              padding:const EdgeInsets.all(18),
              decoration:BoxDecoration(
                color:profit>=0?const Color(0xFFECFDF5):const Color(0xFFFFF1F2),
                borderRadius:BorderRadius.circular(16),
                border:Border.all(
                  color:profit>=0?const Color(0xFF86EFAC):const Color(0xFFFDA4AF),
                ),
              ),
              child:Column(
                children:[
                  Text(
                    posText('Net Profit / Loss • @0', [_day(date)]),
                    style:const TextStyle(fontWeight:FontWeight.w800),
                  ),
                  const SizedBox(height:6),
                  Text(
                    _money(profit),
                    style:TextStyle(
                      fontSize:30,
                      fontWeight:FontWeight.w900,
                      color:profit>=0?const Color(0xFF166534):const Color(0xFF9F1239),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height:14),
            GridView.count(
              crossAxisCount:2,
              shrinkWrap:true,
              physics:const NeverScrollableScrollPhysics(),
              mainAxisSpacing:8,
              crossAxisSpacing:8,
              childAspectRatio:1.9,
              children:[
                _metric(context,posText('Gross Sales'),x['gross']),
                _metric(context,posText('Discount'),x['discount']),
                _metric(context,posText('Net Sales'),x['net']),
                _metric(context,posText('Cash Received'),x['received']),
                _metric(context,posText('Due Created'),x['due']),
                _metric(context,posText('Recovery'),x['recovery']),
                _metric(context,posText('Total Expenses'),x['expenses']),
                _metric(context,posText('COGS'),x['cogs']),
                _metric(context,posText('Gross Profit'),x['grossProfit']),
                _metric(context,posText('Sold Qty'),x['qty']),
                _metric(context,posText('Invoice Count'),x['count']),
                _metric(context,posText('Net Profit / Loss'),x['profit']),
              ],
            ),
            const SizedBox(height:18),
            QamvioSectionTitle(posText('Expense Breakdown')),
            Card(
              child:Column(
                children:[
                  for(final r in (x['expenseBreakdown'] as List<Map<String,Object?>>))
                    ListTile(
                      dense:true,
                      title:Text(posText(r['category'].toString())),
                      trailing:Text(_money(r['amount']),style:const TextStyle(fontWeight:FontWeight.w900)),
                    ),
                ],
              ),
            ),
            const SizedBox(height:18),
            QamvioSectionTitle(posText('Salesman Day Summary')),
            Card(
              child:SingleChildScrollView(
                scrollDirection:Axis.horizontal,
                child:DataTable(
                  columns:[
                    DataColumn(label:Text(posText('Salesman'))),
                    DataColumn(label:Text(posText('Invoices')),numeric:true),
                    DataColumn(label:Text(posText('Sales')),numeric:true),
                    DataColumn(label:Text(posText('Received')),numeric:true),
                    DataColumn(label:Text(posText('Due')),numeric:true),
                    DataColumn(label:Text(posText('Recovery')),numeric:true),
                  ],
                  rows:[
                    for(final r in (x['salesman'] as List<Map<String,Object?>>))
                      DataRow(cells:[
                        DataCell(Text(r['name']?.toString()??posText('Unassigned'))),
                        DataCell(Text(r['invoices'].toString())),
                        DataCell(Text(_money(r['sales']))),
                        DataCell(Text(_money(r['received']))),
                        DataCell(Text(_money(r['due']))),
                        DataCell(Text(_money(r['recovery']))),
                      ]),
                  ],
                ),
              ),
            ),
            const SizedBox(height:18),
            QamvioSectionTitle(posText('Invoices for Date')),
            Card(
              child:SingleChildScrollView(
                scrollDirection:Axis.horizontal,
                child:DataTable(
                  columns:[
                    DataColumn(label:Text(posText('Invoice'))),
                    DataColumn(label:Text(posText('Customer'))),
                    DataColumn(label:Text(posText('Salesman'))),
                    DataColumn(label:Text(posText('Net')),numeric:true),
                    DataColumn(label:Text(posText('Received')),numeric:true),
                    DataColumn(label:Text(posText('Due')),numeric:true),
                  ],
                  rows:[
                    for(final r in (x['invoices'] as List<Map<String,Object?>>))
                      DataRow(cells:[
                        DataCell(Text(r['invoice_no'].toString())),
                        DataCell(Text(r['customer_name']?.toString()??'')),
                        DataCell(Text(r['salesman_name']?.toString()??'')),
                        DataCell(Text(_money(r['total']))),
                        DataCell(Text(_money(r['paid']))),
                        DataCell(Text(_money(r['due']))),
                      ]),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _metric(BuildContext context,String label,dynamic value)=>Card(
    child:Padding(
      padding:const EdgeInsets.all(12),
      child:Column(
        crossAxisAlignment:CrossAxisAlignment.start,
        mainAxisAlignment:MainAxisAlignment.center,
        children:[
          Text(label,style:Theme.of(context).textTheme.bodySmall),
          const SizedBox(height:3),
          Text(
            value is int?value.toString():_money(value),
            style:const TextStyle(fontWeight:FontWeight.w900,fontSize:17),
          ),
        ],
      ),
    ),
  );
}

class CashBookPage extends StatefulWidget {
  const CashBookPage({super.key});

  @override
  State<CashBookPage> createState()=>_CashBookPageState();
}

class _CashBookPageState extends State<CashBookPage> {
  DateTime? from;
  DateTime? to;
  final search=TextEditingController();
  late Future<List<Map<String,Object?>>> future;

  @override
  void initState() {
    super.initState();
    search.addListener(_filterRefresh);
    future=_load();
  }

  @override
  void dispose() {
    search.removeListener(_filterRefresh);
    search.dispose();
    super.dispose();
  }

  void _filterRefresh()=>setState(() {});

  Future<List<Map<String,Object?>>> _load() async {
    final db=await AppDatabase.instance.database;
    final out=<Map<String,Object?>>[];
    final openingRows=await db.query('settings',where:'key IN (?,?)',whereArgs:['opening_cash','opening_cash_date']);
    var openingCash=0.0;
    var openingDate=DateTime.now().toIso8601String().substring(0,10);
    for(final setting in openingRows) {
      if(setting['key']=='opening_cash') openingCash=_n(setting['value']);
      if(setting['key']=='opening_cash_date'&&setting['value']!=null) openingDate=setting['value'].toString();
    }
    if(openingCash>0) {
      out.add({'date':openingDate,'type':posText('Opening Cash'),'ref':posText('OPENING'),'in':openingCash,'out':0.0,'note':posText('Actual cash available when QAMVIO started.')});
    }

    final sales=await db.query('sales');
    for(final x in sales) {
      final date=x['business_date']??x['created_at'];
      if(_n(x['paid'])>0) {
        out.add({
          'date':date,'type':posText('Sale Cash'),'ref':x['invoice_no'],
          'in':_n(x['paid']),'out':0.0,'note':x['note']??'',
        });
      }
      if(_n(x['oil'])>0) {
        out.add({
          'date':date,'type':posText('Oil Expense'),'ref':x['invoice_no'],
          'in':0.0,'out':_n(x['oil']),'note':posText('Invoice @0', [x['invoice_no']]),
        });
      }
      if(_n(x['other'])>0) {
        out.add({
          'date':date,'type':posText('Other Expense'),'ref':x['invoice_no'],
          'in':0.0,'out':_n(x['other']),'note':posText('Invoice @0', [x['invoice_no']]),
        });
      }
    }

    final purchases=await db.query('purchases');
    for(final x in purchases) {
      if(_n(x['paid'])<=0) continue;
      out.add({
        'date':x['business_date']??x['created_at'],
        'type':posText('Purchase Payment'),
        'ref':x['invoice_no']??x['id'],
        'in':0.0,'out':_n(x['paid']),'note':x['note']??'',
      });
    }

    final expenses=await db.query('expenses');
    for(final x in expenses) {
      out.add({
        'date':x['business_date']??x['created_at'],
        'type':posText('Expense / @0', [posText(x['category']?.toString()??'')]),
        'ref':x['id'],
        'in':0.0,'out':_n(x['amount']),
        'note':'${x['name']??''} ${x['note']??''}'.trim(),
      });
    }

    out.sort((a,b)=>a['date'].toString().compareTo(b['date'].toString()));
    var running=0.0;
    for(final x in out) {
      running+=_n(x['in'])-_n(x['out']);
      x['balance']=running;
    }
    return out;
  }

  List<Map<String,Object?>> _filtered(List<Map<String,Object?>> rows) {
    final q=search.text.trim().toLowerCase();
    return rows.where((x) {
      final ds=x['date'].toString().split('T').first;
      final d=DateTime.tryParse(ds);
      if(from!=null&&d!=null&&d.isBefore(DateTime(from!.year,from!.month,from!.day))) return false;
      if(to!=null&&d!=null&&d.isAfter(DateTime(to!.year,to!.month,to!.day))) return false;
      if(q.isEmpty) return true;
      return [x['type'],x['ref'],x['note'],x['date']]
        .join(' ').toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _pick(bool start) async {
    final current=start?(from??DateTime.now()):(to??DateTime.now());
    final d=await showDatePicker(
      context:context,
      firstDate:DateTime(2000),
      lastDate:DateTime(2100),
      initialDate:current,
    );
    if(d!=null) {
      setState(() {
        if(start) {
          from=d;
        } else {
          to=d;
        }
      });
    }
  }

  Future<void> printBook(List<Map<String,Object?>> rows) async {
    final filtered=_filtered(rows);
    final doc=pw.Document();
    doc.addPage(
      pw.MultiPage(
        theme: await receiptTheme(),
        textDirection: usePashto ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        pageFormat:PdfPageFormat.a4,
        build:(ctx)=>[
          pw.Text(posText('QAMVIO POS — Cash Book'),style:pw.TextStyle(fontSize:20,fontWeight:pw.FontWeight.bold)),
          pw.Text(
            posText('From: @0   To: @1   Search: @2', [from==null?posText('All'):_day(from!), to==null?posText('All'):_day(to!), search.text]),
          ),
          pw.SizedBox(height:10),
          pw.TableHelper.fromTextArray(
            headers:[posText('Date'),posText('Type'),posText('Reference'),posText('Cash In'),posText('Cash Out'),posText('Running Balance'),posText('Note')],
            data:[
              for(final x in filtered)
                [
                  x['date'].toString().split('T').first,
                  x['type'],x['ref']??'',
                  _money(x['in']),_money(x['out']),_money(x['balance']),x['note']??'',
                ],
            ],
          ),
        ],
      ),
    );
    await Printing.layoutPdf(name:'QAMVIO-cash-book.pdf',onLayout:(_)=>doc.save());
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(
      title:Text(posText('Cash Book'),style:TextStyle(fontWeight:FontWeight.w900)),
      actions:[
        IconButton(
          tooltip:posText('Print Cash Book'),
          onPressed:()=>future.then(printBook),
          icon:const Icon(Icons.print_rounded),
        ),
      ],
    ),
    body:FutureBuilder<List<Map<String,Object?>>>(
      future:future,
      builder:(context,snapshot) {
        if(snapshot.hasError) return Center(child:Text(posText('Unable to load Cash Book: @0', [posError(snapshot.error)])));
        if(!snapshot.hasData) return const Center(child:CircularProgressIndicator());
        final all=snapshot.data!;
        final rows=_filtered(all);
        final cashIn=rows.fold<double>(0,(a,x)=>a+_n(x['in']));
        final cashOut=rows.fold<double>(0,(a,x)=>a+_n(x['out']));
        final balance=cashIn-cashOut;
        final cs=Theme.of(context).colorScheme;
        return RefreshIndicator(
          onRefresh:() async { setState(()=>future=_load()); await future; },
          child:ListView(
            physics:const AlwaysScrollableScrollPhysics(),
            padding:const EdgeInsets.fromLTRB(16,12,16,100),
            children:[
              Container(
                padding:const EdgeInsets.all(20),
                decoration:BoxDecoration(
                  gradient:const LinearGradient(
                    colors:[Color(0xFF102A56),Color(0xFF2456A6),Color(0xFF287EAA)],
                    begin:Alignment.topLeft,end:Alignment.bottomRight,
                  ),
                  borderRadius:BorderRadius.circular(26),
                  boxShadow:const [BoxShadow(color:Color(0x222456A6),blurRadius:22,offset:Offset(0,9))],
                ),
                child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                  Row(children:[
                    Container(
                      padding:const EdgeInsets.all(11),
                      decoration:BoxDecoration(color:Colors.white.withValues(alpha:.14),borderRadius:BorderRadius.circular(15)),
                      child:const Icon(Icons.account_balance_wallet_rounded,color:Colors.white,size:25),
                    ),
                    const SizedBox(width:12),
                    Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                      Text(posText('QAMVIO • CASH CONTROL'),style:TextStyle(color:Color(0xFFD8E7FF),fontSize:10,fontWeight:FontWeight.w800,letterSpacing:1.3)),
                      SizedBox(height:3),
                      Text(posText('Real cash movements'),style:TextStyle(color:Colors.white,fontSize:20,fontWeight:FontWeight.w900)),
                    ])),
                    IconButton(
                      tooltip:posText('Print report'),
                      onPressed:()=>printBook(all),
                      icon:const Icon(Icons.ios_share_rounded,color:Colors.white),
                    ),
                  ]),
                  const SizedBox(height:20),
                  Text(posText('NET CASH MOVEMENT'),style:TextStyle(color:Colors.white.withValues(alpha:.75),fontSize:11,fontWeight:FontWeight.w800,letterSpacing:1.1)),
                  const SizedBox(height:5),
                  Text(_money(balance),maxLines:1,overflow:TextOverflow.ellipsis,
                    style:const TextStyle(color:Colors.white,fontSize:30,fontWeight:FontWeight.w900)),
                  const SizedBox(height:6),
                  Text(posText('Based on recorded cash only'),style:TextStyle(color:Colors.white.withValues(alpha:.78),fontSize:12)),
                ]),
              ),
              const SizedBox(height:14),
              Row(children:[
                Expanded(child:_summary(context,posText('Cash In'),cashIn,QamvioUi.success,Icons.south_west_rounded)),
                const SizedBox(width:10),
                Expanded(child:_summary(context,posText('Cash Out'),cashOut,QamvioUi.danger,Icons.north_east_rounded)),
              ]),
              const SizedBox(height:14),
              Container(
                padding:const EdgeInsets.all(14),
                decoration:BoxDecoration(
                  color:cs.surfaceContainerHighest.withValues(alpha:.55),
                  borderRadius:BorderRadius.circular(18),
                  border:Border.all(color:cs.outlineVariant.withValues(alpha:.55)),
                ),
                child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
                  Icon(Icons.info_outline_rounded,color:cs.primary,size:20),
                  const SizedBox(width:10),
                  Expanded(child:Text(
                    posText('Only actual cash received or paid appears here. Customer, salesman and supplier balance adjustments do not change cash.'),
                    style:TextStyle(fontSize:12,height:1.4,fontWeight:FontWeight.w500),
                  )),
                ]),
              ),
              const SizedBox(height:16),
              TextField(
                controller:search,
                decoration:InputDecoration(
                  hintText:posText('Search cash movements...'),
                  prefixIcon:const Icon(Icons.search_rounded),
                  suffixIcon:search.text.isEmpty?null:IconButton(
                    onPressed:search.clear,icon:const Icon(Icons.close_rounded),
                  ),
                  filled:true,
                  fillColor:cs.surface,
                  border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide.none),
                ),
              ),
              const SizedBox(height:10),
              Wrap(spacing:8,runSpacing:8,children:[
                _dateFilter(context,posText('From'),from,()=>_pick(true)),
                _dateFilter(context,posText('To'),to,()=>_pick(false)),
                OutlinedButton.icon(
                  onPressed:()=>setState(() { from=null; to=null; search.clear(); }),
                  icon:const Icon(Icons.filter_alt_off_rounded,size:17),
                  label:Text(posText('Clear filters')),
                ),
              ]),
              const SizedBox(height:18),
              Row(children:[
                Expanded(child:Text(posText('Transaction history'),style:TextStyle(fontSize:18,fontWeight:FontWeight.w900))),
                Text(posText('@0 entries', [rows.length]),style:TextStyle(color:cs.onSurfaceVariant,fontSize:12,fontWeight:FontWeight.w700)),
              ]),
              const SizedBox(height:10),
              if(rows.isEmpty)
                Container(
                  padding:const EdgeInsets.symmetric(vertical:34,horizontal:20),
                  decoration:BoxDecoration(color:cs.surface,borderRadius:BorderRadius.circular(20),border:Border.all(color:cs.outlineVariant)),
                  child:Column(children:[
                    Icon(Icons.receipt_long_rounded,size:38,color:cs.onSurfaceVariant),
                    const SizedBox(height:10),
                    Text(posText('No cash movements yet'),style:TextStyle(fontWeight:FontWeight.w900,fontSize:16)),
                    const SizedBox(height:5),
                    Text(posText('When you record real cash received or paid, it will appear here.'),textAlign:TextAlign.center,style:TextStyle(color:cs.onSurfaceVariant,fontSize:12)),
                  ]),
                )
              else
                ...rows.reversed.map((x)=>_cashMovementTile(context,x)),
            ],
          ),
        );
      },
    ),
  );

  Widget _dateFilter(BuildContext context,String label,DateTime? value,VoidCallback onTap)=>OutlinedButton.icon(
    onPressed:onTap,
    icon:const Icon(Icons.calendar_month_rounded,size:16),
    label:Text('$label: ${value==null?posText('All'):_day(value)}'),
  );

  Widget _cashMovementTile(BuildContext context,Map<String,Object?> x) {
    final incoming=_n(x['in'])>0;
    final amount=incoming?_n(x['in']):_n(x['out']);
    final color=incoming?QamvioUi.success:QamvioUi.danger;
    final cs=Theme.of(context).colorScheme;
    return Card(
      elevation:0,
      margin:const EdgeInsets.only(bottom:9),
      shape:RoundedRectangleBorder(
        borderRadius:BorderRadius.circular(18),
        side:BorderSide(color:cs.outlineVariant.withValues(alpha:.55)),
      ),
      child:Padding(
        padding:const EdgeInsets.all(14),
        child:Row(children:[
          Container(
            width:42,height:42,
            decoration:BoxDecoration(color:color.withValues(alpha:.10),borderRadius:BorderRadius.circular(13)),
            child:Icon(incoming?Icons.south_west_rounded:Icons.north_east_rounded,color:color),
          ),
          const SizedBox(width:12),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(x['type'].toString(),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:13)),
            const SizedBox(height:4),
            Text('${x['date'].toString().split('T').first} • ${x['ref']??''}',maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(color:cs.onSurfaceVariant,fontSize:11)),
            if((x['note']??'').toString().trim().isNotEmpty) ...[
              const SizedBox(height:3),
              Text(x['note'].toString(),maxLines:2,overflow:TextOverflow.ellipsis,style:TextStyle(color:cs.onSurfaceVariant,fontSize:11)),
            ],
          ])),
          const SizedBox(width:8),
          Column(crossAxisAlignment:CrossAxisAlignment.end,children:[
            Text('${incoming?'+':'−'}${_money(amount)}',style:TextStyle(color:color,fontWeight:FontWeight.w900,fontSize:13)),
            const SizedBox(height:4),
            Text(posText('Bal. @0', [_money(x['balance'])]),style:TextStyle(color:cs.onSurfaceVariant,fontSize:10,fontWeight:FontWeight.w600)),
          ]),
        ]),
      ),
    );
  }

  Widget _summary(BuildContext context,String label,double value,Color color,IconData icon)=>Card(
    elevation:0,
    shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18),side:BorderSide(color:Theme.of(context).colorScheme.outlineVariant.withValues(alpha:.55))),
    child:Padding(
      padding:const EdgeInsets.all(14),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Icon(icon,color:color,size:17),const SizedBox(width:7),Text(label,style:Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight:FontWeight.w800))]),
        const SizedBox(height:8),
        Text(_money(value),maxLines:1,overflow:TextOverflow.ellipsis,style:TextStyle(fontWeight:FontWeight.w900,fontSize:18,color:color)),
      ]),
    ),
  );
}
