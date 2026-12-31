import 'package:qamvio_pos/core/localization/pashto.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/app_database.dart';
import '../../core/security/local_auth_service.dart';
import '../../core/share/whatsapp_share.dart';
import '../../core/ui/qamvio_ui.dart';

class SalesmenPage extends StatefulWidget {
  const SalesmenPage({super.key});

  @override
  State<SalesmenPage> createState()=>_SalesmenPageState();
}

class _SalesmenPageState extends State<SalesmenPage> {
  List<Map<String,Object?>> rows=const [];
  bool loading=true;
  String editingId='';

  final name=TextEditingController();
  final phone=TextEditingController();
  final creditLimit=TextEditingController(text:'0');
  final note=TextEditingController();

  bool get canEdit=>LocalAuthService.instance.canEdit;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    creditLimit.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> load() async {
    final db=await AppDatabase.instance.database;
    final user=LocalAuthService.instance.current;
    var r=await db.rawQuery(
      "SELECT sm.*,"
      "COALESCE((SELECT SUM(s.due-s.recovery) FROM sales s "
      "WHERE s.salesman_id=sm.id AND s.customer_id IS NULL),0)+"
      "COALESCE((SELECT SUM(CASE WHEN l.type='payment' THEN -l.amount ELSE l.amount END) "
      "FROM salesman_loans l WHERE l.salesman_id=sm.id "
      "AND COALESCE(l.source,'manual') NOT IN ('sale_due','sale_recovery')),0) current_due,"
      "(SELECT COUNT(*) FROM customers c WHERE c.salesman_id=sm.id) customers_count "
      "FROM salesmen sm ORDER BY sm.name COLLATE NOCASE",
    );
    if(user?.role==UserRole.salesman) {
      r=r.where((x)=>x['id']?.toString()==user?.salesmanId).toList();
    }
    if(!mounted) return;
    setState(() {
      rows=r;
      loading=false;
    });
  }

  void resetForm() {
    setState(() {
      editingId='';
      name.clear();
      phone.clear();
      creditLimit.text='0';
      note.clear();
    });
  }

  void edit(Map<String,Object?> x) {
    if(!canEdit) return;
    setState(() {
      editingId=x['id'].toString();
      name.text=x['name'].toString();
      phone.text=x['phone']?.toString()??'';
      creditLimit.text=QamvioUi.money(x['credit_limit']);
      note.text=x['note']?.toString()??'';
    });
  }

  Future<void> save() async {
    if(!canEdit) return;
    final n=name.text.trim();
    if(n.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content:Text(posText('Salesman name required.'))),
      );
      return;
    }
    final db=await AppDatabase.instance.database;
    final duplicate=await db.rawQuery(
      'SELECT id FROM salesmen WHERE lower(name)=lower(?) AND id<>? LIMIT 1',
      [n,editingId],
    );
    if(duplicate.isNotEmpty) {
      if(mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content:Text(posText('Salesman already exists.'))),
        );
      }
      return;
    }
    await AppDatabase.instance.saveSalesman(
      id:editingId.isEmpty?DateTime.now().microsecondsSinceEpoch.toString():editingId,
      name:n,
      phone:phone.text.trim(),
      commission:0,
      creditLimit:double.tryParse(creditLimit.text.trim())??0,
      note:note.text.trim(),
      active:true,
    );
    resetForm();
    await load();
  }

  Future<void> remove(Map<String,Object?> x) async {
    if(!LocalAuthService.instance.canDelete) return;
    final ok=await showDialog<bool>(
      context:context,
      builder:(ctx)=>AlertDialog(
        title:Text(posText('Delete Salesman?')),
        content:Text(posText('Move "@0" to Recycle Bin? Linked sales/loans must be removed first.', [x['name']])),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(posText('Cancel'))),
          FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(posText('Delete'))),
        ],
      ),
    )??false;
    if(!ok) return;
    try {
      await AppDatabase.instance.softDeleteById('salesmen',x['id'].toString());
      await load();
    } catch(e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));
    }
  }

  Future<void> shareAll() async {
    final b=StringBuffer(posText('QAMVIO POS — Salesman Outstanding\n\n'));
    for(final x in rows) {
      b.writeln('${x['name']}: ${QamvioUi.money(x['current_due'])}');
    }
    await WhatsAppShare.send(b.toString());
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(posText('Salesmen'))),
    body:loading
      ?const Center(child:CircularProgressIndicator())
      :ListView(
        padding:QamvioUi.pagePadding,
        children:[
          const SizedBox(height:8),
          if(canEdit)
            Card(
              child:Padding(
                padding:const EdgeInsets.all(14),
                child:Wrap(
                  spacing:10,
                  runSpacing:10,
                  crossAxisAlignment:WrapCrossAlignment.end,
                  children:[
                    SizedBox(width:230,child:TextField(controller:name,decoration:InputDecoration(labelText:posText('Salesman Name')))),
                    SizedBox(width:210,child:TextField(controller:phone,keyboardType:TextInputType.phone,decoration:InputDecoration(labelText:posText('Phone (with country code)'),hintText:'93701234567'))),
                    SizedBox(width:150,child:TextField(controller:creditLimit,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:posText('Credit Limit')))),
                    SizedBox(width:240,child:TextField(controller:note,decoration:InputDecoration(labelText:posText('Note')))),
                    FilledButton(onPressed:save,child:Text(editingId.isEmpty?posText('Save Salesman'):posText('Update'))),
                    if(editingId.isNotEmpty)
                      OutlinedButton(onPressed:resetForm,child:Text(posText('Cancel Edit'))),
                  ],
                ),
              ),
            ),
          const SizedBox(height:10),
          Card(
            child:SingleChildScrollView(
              scrollDirection:Axis.horizontal,
              child:DataTable(
                columns:[
                  DataColumn(label:Text(posText('Salesman'))),
                  DataColumn(label:Text(posText('Phone'))),
                  DataColumn(label:Text(posText('Credit Limit')),numeric:true),
                  DataColumn(label:Text(posText('Current Due')),numeric:true),
                  DataColumn(label:Text(posText('Customers')),numeric:true),
                  DataColumn(label:Text(posText('Note'))),
                  DataColumn(
                    label:TextButton.icon(
                      onPressed:rows.isEmpty?null:shareAll,
                      icon:const Icon(Icons.chat_rounded),
                      label:Text(posText('WhatsApp All')),
                    ),
                  ),
                ],
                rows:[
                  for(final x in rows)
                    DataRow(cells:[
                      DataCell(Text(x['name'].toString(),style:const TextStyle(fontWeight:FontWeight.w800))),
                      DataCell(Text(x['phone']?.toString()??'')),
                      DataCell(Text(QamvioUi.money(x['credit_limit']))),
                      DataCell(Text(QamvioUi.money(x['current_due']),style:const TextStyle(fontWeight:FontWeight.w900))),
                      DataCell(Text(x['customers_count'].toString())),
                      DataCell(Text(x['note']?.toString()??'')),
                      DataCell(Row(
                        mainAxisSize:MainAxisSize.min,
                        children:[
                          IconButton(
                            tooltip:posText('WhatsApp'),
                            onPressed:()=>WhatsAppShare.shareSalesmanCredit(x),
                            icon:const Icon(Icons.chat_rounded),
                          ),
                          if(canEdit)
                            IconButton(
                              tooltip:posText('Edit'),
                              onPressed:()=>edit(x),
                              icon:const Icon(Icons.edit_outlined),
                            ),
                          if(LocalAuthService.instance.canDelete)
                            IconButton(
                              tooltip:posText('Delete'),
                              onPressed:()=>remove(x),
                              icon:const Icon(Icons.delete_outline_rounded),
                            ),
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
