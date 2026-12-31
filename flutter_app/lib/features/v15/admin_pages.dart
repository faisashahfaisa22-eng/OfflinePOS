import 'package:qamvio_pos/core/localization/pashto.dart';
import 'package:cryptography/cryptography.dart'
    show SecretBoxAuthenticationError;
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

import '../../core/database/app_database.dart';
import '../../core/security/crypto_utils.dart';
import '../../core/security/local_auth_service.dart';
import '../../core/ui/qamvio_ui.dart';
import '../about_pos.dart';

class RecycleBinPage extends StatefulWidget {
  const RecycleBinPage({super.key});

  @override
  State<RecycleBinPage> createState()=>_RecycleBinPageState();
}

class _RecycleBinPageState extends State<RecycleBinPage> {
  List<Map<String,Object?>> rows=const [];
  bool loading=true;
  final search=TextEditingController();

  @override
  void initState() {
    super.initState();
    search.addListener(_refresh);
    load();
  }

  @override
  void dispose() {
    search.removeListener(_refresh);
    search.dispose();
    super.dispose();
  }

  void _refresh()=>setState(() {});

  Future<void> load() async {
    final db=await AppDatabase.instance.database;
    final r=await db.query('recycle_bin',orderBy:'deleted_at DESC');
    if(!mounted) return;
    setState(() {
      rows=r;
      loading=false;
    });
  }

  List<Map<String,Object?>> get filtered {
    final q=search.text.trim().toLowerCase();
    if(q.isEmpty) return rows;
    return rows.where((x)=>[
      x['section'],
      x['label'],
      x['record_json'],
    ].join(' ').toLowerCase().contains(q)).toList();
  }

  Future<void> restore(Map<String,Object?> x) async {
    try {
      await AppDatabase.instance.restoreRecycle(x['id'].toString());
      await load();
    } catch(e) {
      if(!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(posText('Restore failed: @0', [posError(e)]))));
    }
  }

  Future<void> forever(Map<String,Object?> x) async {
    final ok=await showDialog<bool>(
      context:context,
      builder:(ctx)=>AlertDialog(
        title:Text(posText('Delete Forever?')),
        content:Text(posText('This removes the recycle record permanently. It cannot be restored.')),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(posText('Cancel'))),
          FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(posText('Delete Forever'))),
        ],
      ),
    );
    if(ok==true) {
      await AppDatabase.instance.deleteRecycleForever(x['id'].toString());
      await load();
    }
  }

  Future<void> empty() async {
    if(rows.isEmpty) return;
    final ok=await showDialog<bool>(
      context:context,
      builder:(ctx)=>AlertDialog(
        title:Text(posText('Empty Recycle Bin?')),
        content:Text(posText('Permanently delete all @0 recycle records?', [rows.length])),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(posText('Cancel'))),
          FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(posText('Empty Recycle Bin'))),
        ],
      ),
    );
    if(ok==true) {
      final db=await AppDatabase.instance.database;
      await db.delete('recycle_bin');
      await load();
    }
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(
      title:Text(posText('Recycle Bin')),
      actions:[
        IconButton(
          tooltip:posText('Empty Recycle Bin'),
          onPressed:rows.isEmpty?null:empty,
          icon:const Icon(Icons.delete_forever_outlined),
        ),
      ],
    ),
    body:loading
      ?const Center(child:CircularProgressIndicator())
      :ListView(
        padding:QamvioUi.pagePadding,
        children:[
          QamvioPageIntro(
            title:posText('Recycle Bin'),
            subtitle:posText('Restore deleted business records or delete them forever.'),
            icon:Icons.recycling_rounded,
          ),
          const SizedBox(height:16),
          TextField(
            controller:search,
            decoration:InputDecoration(
              labelText:posText('Search recycle bin'),
              prefixIcon:Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height:14),
          if(filtered.isEmpty)
            QamvioEmptyState(
              icon:Icons.recycling_outlined,
              title:posText('Recycle Bin is empty'),
              subtitle:posText('Soft-deleted records will appear here.'),
            )
          else
            ...filtered.map((x)=>Card(
              margin:const EdgeInsets.only(bottom:8),
              child:Padding(
                padding:const EdgeInsets.all(12),
                child:Column(
                  crossAxisAlignment:CrossAxisAlignment.start,
                  children:[
                    Row(
                      children:[
                        Expanded(
                          child:Text(
                            x['label']?.toString()??x['id'].toString(),
                            style:const TextStyle(fontWeight:FontWeight.w900),
                          ),
                        ),
                        Container(
                          padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),
                          decoration:BoxDecoration(
                            color:const Color(0xFFF1F5F9),
                            borderRadius:BorderRadius.circular(999),
                          ),
                          child:Text(
                            x['section'].toString(),
                            style:const TextStyle(fontSize:10,fontWeight:FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height:4),
                    Text(
                      posText('Deleted: @0', [x['deleted_at']]),
                      style:Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height:10),
                    Row(
                      children:[
                        Expanded(
                          child:OutlinedButton.icon(
                            onPressed:()=>restore(x),
                            icon:const Icon(Icons.restore_rounded),
                            label:Text(posText('Restore')),
                          ),
                        ),
                        const SizedBox(width:8),
                        Expanded(
                          child:OutlinedButton.icon(
                            onPressed:()=>forever(x),
                            icon:const Icon(Icons.delete_forever_outlined),
                            label:Text(posText('Delete Forever')),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )),
        ],
      ),
  );
}

class DeleteEntryPage extends StatefulWidget {
  const DeleteEntryPage({super.key});

  @override
  State<DeleteEntryPage> createState()=>_DeleteEntryPageState();
}

class _DeleteEntryPageState extends State<DeleteEntryPage> {
  static Map<String,String> get sections=><String,String>{
    'sales':posText('Sales'),
    'purchases':posText('Purchases'),
    'salesmen':posText('Salesmen'),
    'customerLoans':posText('Customer Loans'),
    'salesmanLoans':posText('Salesman Loans'),
    'supplierTransactions':posText('Supplier Payment / Receipt'),
    'expenses':posText('Expenses'),
    'capital':posText('Owner / Partner Money'),
    'stockAdjustments':posText('Stock Adjustments'),
    'customers':posText('Customers'),
    'suppliers':posText('Suppliers'),
    'products':posText('Products'),
  };
  String section='sales';
  String clearSection='sales';
  final id=TextEditingController();
  bool busy=false;

  @override
  void dispose() {
    id.dispose();
    super.dispose();
  }

  Future<void> deleteOne() async {
    if(id.text.trim().isEmpty||busy) return;
    setState(()=>busy=true);
    try {
      await AppDatabase.instance.softDeleteById(section,id.text.trim());
      id.clear();
      if(mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content:Text(posText('Record moved to Recycle Bin.'))),
        );
      }
    } catch(e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));
    } finally {
      if(mounted) setState(()=>busy=false);
    }
  }

  Future<void> clearAll() async {
    if(busy) return;
    final ok=await showDialog<bool>(
      context:context,
      builder:(ctx)=>AlertDialog(
        title:Text(posText('Clear @0?', [posText(sections[clearSection] ?? '')])),
        content:Text(
          posText('Every record in this section will be moved to Recycle Bin one by one. Make a backup first.'),
        ),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(posText('Cancel'))),
          FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(posText('Clear Section'))),
        ],
      ),
    );
    if(ok!=true) return;
    setState(()=>busy=true);
    try {
      await AppDatabase.instance.clearSectionToRecycle(clearSection);
      if(mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content:Text(posText('Section moved to Recycle Bin.'))),
        );
      }
    } catch(e) {
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));
    } finally {
      if(mounted) setState(()=>busy=false);
    }
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(posText('Delete Entry'))),
    body:ListView(
      padding:QamvioUi.pagePadding,
      children:[
        QamvioPageIntro(
          title:posText('Delete Entry'),
          subtitle:posText('Delete one wrong entry or clear a data section. Always make a backup first.'),
          icon:Icons.delete_sweep_rounded,
        ),
        const SizedBox(height:16),
        Card(
          child:Padding(
            padding:const EdgeInsets.all(16),
            child:Column(
              crossAxisAlignment:CrossAxisAlignment.stretch,
              children:[
                Text(posText('Delete by Record ID'),style:TextStyle(fontWeight:FontWeight.w900,fontSize:18)),
                const SizedBox(height:12),
                DropdownButtonFormField<String>(
                  initialValue:section,
                  decoration:InputDecoration(labelText:posText('Section')),
                  items:[
                    for(final e in sections.entries)
                      DropdownMenuItem(value:e.key,child:Text(e.value)),
                  ],
                  onChanged:(v)=>setState(()=>section=v??section),
                ),
                const SizedBox(height:10),
                TextField(
                  controller:id,
                  decoration:InputDecoration(
                    labelText:posText('Record ID'),
                    prefixIcon:Icon(Icons.tag_rounded),
                  ),
                ),
                const SizedBox(height:12),
                FilledButton.icon(
                  onPressed:busy?null:deleteOne,
                  icon:const Icon(Icons.delete_outline_rounded),
                  label:Text(posText('Delete Record')),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height:14),
        Card(
          child:Padding(
            padding:const EdgeInsets.all(16),
            child:Column(
              crossAxisAlignment:CrossAxisAlignment.stretch,
              children:[
                Text(posText('Clear Whole Section'),style:TextStyle(fontWeight:FontWeight.w900,fontSize:18)),
                const SizedBox(height:12),
                DropdownButtonFormField<String>(
                  initialValue:clearSection,
                  decoration:InputDecoration(labelText:posText('Section')),
                  items:[
                    for(final e in sections.entries)
                      DropdownMenuItem(value:e.key,child:Text(e.value)),
                  ],
                  onChanged:(v)=>setState(()=>clearSection=v??clearSection),
                ),
                const SizedBox(height:12),
                OutlinedButton.icon(
                  onPressed:busy?null:clearAll,
                  icon:const Icon(Icons.delete_forever_outlined),
                  label:Text(posText('Clear Section')),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class SafetyCenterPage extends StatefulWidget {
  const SafetyCenterPage({super.key});

  @override
  State<SafetyCenterPage> createState()=>_SafetyCenterPageState();
}

class _SafetyCenterPageState extends State<SafetyCenterPage> {
  Map<String,String> settings=const {};
  bool loading=true;
  String testResult='';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final db=await AppDatabase.instance.database;
    final rows=await db.query('settings');
    final m=<String,String>{};
    for(final x in rows) {
      m[x['key'].toString()]=x['value']?.toString()??'';
    }
    if(!mounted) return;
    setState(() {
      settings=m;
      loading=false;
    });
  }

  Future<void> editBusiness() async {
    final name=TextEditingController(text:settings['business_name']??'');
    final phone=TextEditingController(text:settings['business_phone']??'');
    final address=TextEditingController(text:settings['business_address']??'');
    final currency=TextEditingController(text:settings['currency']??'AFN');
    final type=TextEditingController(text:settings['business_type']??'General');
    final ok=await showDialog<bool>(
      context:context,
      builder:(ctx)=>AlertDialog(
        title:Text(posText('Business Setup')),
        content:SingleChildScrollView(
          child:Column(
            mainAxisSize:MainAxisSize.min,
            children:[
              TextField(controller:name,decoration:InputDecoration(labelText:posText('Business Name'))),
              const SizedBox(height:10),
              TextField(controller:phone,decoration:InputDecoration(labelText:posText('Phone'))),
              const SizedBox(height:10),
              TextField(controller:address,decoration:InputDecoration(labelText:posText('Address'))),
              const SizedBox(height:10),
              TextField(controller:currency,decoration:InputDecoration(labelText:posText('Currency'))),
              const SizedBox(height:10),
              TextField(controller:type,decoration:InputDecoration(labelText:posText('Business Type'))),
            ],
          ),
        ),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(posText('Cancel'))),
          FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(posText('Save'))),
        ],
      ),
    );
    if(ok==true) {
      final db=await AppDatabase.instance.database;
      final now=DateTime.now().toUtc().toIso8601String();
      final values={
        'business_name':name.text.trim(),
        'business_phone':phone.text.trim(),
        'business_address':address.text.trim(),
        'currency':currency.text.trim(),
        'business_type':type.text.trim(),
      };
      await db.transaction((txn) async {
        for(final e in values.entries) {
          await txn.insert(
            'settings',
            {'key':e.key,'value':e.value,'updated_at':now},
            conflictAlgorithm:ConflictAlgorithm.replace,
          );
        }
      });
      await load();
    }
    name.dispose();
    phone.dispose();
    address.dispose();
    currency.dispose();
    type.dispose();
  }

  Future<void> editOpeningCash() async {
    final amount=TextEditingController(text:settings['opening_cash']??'0');
    DateTime date=DateTime.tryParse(settings['opening_cash_date']??'')??DateTime.now();
    final ok=await showDialog<bool>(
      context:context,
      builder:(ctx)=>StatefulBuilder(
        builder:(ctx,setLocal)=>AlertDialog(
          title:Text(posText('Opening Cash')),
          content:Column(mainAxisSize:MainAxisSize.min,children:[
            Text(posText('Enter only the actual cash available when you started using QAMVIO. Enter 0 if there was no cash.')),
            const SizedBox(height:14),
            TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:InputDecoration(labelText:posText('Opening Cash Amount'),prefixIcon:Icon(Icons.payments_outlined))),
            const SizedBox(height:10),
            ListTile(
              contentPadding:EdgeInsets.zero,
              leading:const Icon(Icons.calendar_month_outlined),
              title:Text(posText('Opening Date')),
              subtitle:Text(date.toIso8601String().substring(0,10)),
              onTap:() async {
                final picked=await showDatePicker(context:ctx,firstDate:DateTime(2000),lastDate:DateTime(2100),initialDate:date);
                if(picked!=null) setLocal(()=>date=picked);
              },
            ),
          ]),
          actions:[
            TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(posText('Cancel'))),
            FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(posText('Save Opening Cash'))),
          ],
        ),
      ),
    );
    if(ok==true) {
      final value=double.tryParse(amount.text.trim().replaceAll(',',''));
      if(value==null||value<0) {
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(posText('Enter a valid amount of 0 or more.'))));
      } else {
        final db=await AppDatabase.instance.database;
        final now=DateTime.now().toUtc().toIso8601String();
        await db.transaction((txn) async {
          await txn.insert('settings',{'key':'opening_cash','value':value.toString(),'updated_at':now},conflictAlgorithm:ConflictAlgorithm.replace);
          await txn.insert('settings',{'key':'opening_cash_date','value':date.toIso8601String().substring(0,10),'updated_at':now},conflictAlgorithm:ConflictAlgorithm.replace);
        });
        await load();
      }
    }
    amount.dispose();
  }

  Future<void> selfTest() async {
    setState(() => testResult = posText('Running…'));
    final lines = <String>[];

    // 1) SQLCipher integrity + schema
    try {
      final db = await AppDatabase.instance.database;
      final integrity = await db.rawQuery('PRAGMA integrity_check');
      final value = integrity.isEmpty
          ? 'unknown'
          : integrity.first.values.first?.toString() ?? 'unknown';
      lines.add(posText('SQLCipher DB integrity: @0', [value]));

      final tables = Sqflite.firstIntValue(
            await db.rawQuery(
              "SELECT COUNT(*) FROM sqlite_master WHERE type='table'",
            ),
          ) ??
          0;
      lines.add(posText('Schema tables present: @0', [tables]));
    } catch (e) {
      lines.add(posText('SQLCipher DB check FAILED: @0', [posError(e)]));
    }

    // 2) Auth state
    final auth = LocalAuthService.instance;
    lines.add(posText('Local login unlocked: @0', [auth.unlocked ? posText('YES') : posText('NO')]));
    lines.add(posText('Active users: @0', [auth.users.where((u) => u.active).length]));

    // 3) PBKDF2 determinism
    try {
      final k1 = await CryptoUtils.deriveKey(
        'selftest-pw',
        'aabb',
        iterations: 1000,
      );
      final k2 = await CryptoUtils.deriveKey(
        'selftest-pw',
        'aabb',
        iterations: 1000,
      );
      lines.add(
        posText('PBKDF2 iterations (production): @0', [CryptoUtils.kdfIterations]),
      );
      lines.add(
        posText('PBKDF2 deterministic: @0', [CryptoUtils.constantTimeEquals(k1, k2) ? posText('YES') : posText('NO')]),
      );
      lines.add(posText('PBKDF2 key length: @0 bytes', [k1.length]));
    } catch (e) {
      lines.add(posText('PBKDF2 FAILED: @0', [posError(e)]));
    }

    // 4) AES-GCM round trip + wrong-key rejection
    try {
      final key = CryptoUtils.randomBytes(32);
      final box = await CryptoUtils.encryptBox(
        const [1, 2, 3, 4, 5, 6, 7, 8],
        key,
      );
      final clear = await CryptoUtils.decryptBox(box, key);
      final ok = CryptoUtils.constantTimeEquals(
        clear,
        const [1, 2, 3, 4, 5, 6, 7, 8],
      );
      lines.add(posText('AES-GCM round trip: @0', [ok ? posText('YES') : posText('NO')]));

      var wrongKeyRejected = false;
      try {
        await CryptoUtils.decryptBox(
          box,
          CryptoUtils.randomBytes(32),
        );
      } on SecretBoxAuthenticationError {
        wrongKeyRejected = true;
      } catch (_) {
        // A non-authentication crypto error is still a failed self-test.
      }
      lines.add(
        posText('AES-GCM wrong-key rejected: @0', [wrongKeyRejected ? posText('YES') : posText('NO')]),
      );
    } catch (e) {
      lines.add(posText('AES-GCM FAILED: @0', [posError(e)]));
    }

    // 5) Recovery code format
    try {
      final code = CryptoUtils.generateRecoveryCode();
      final normalized =
          CryptoUtils.normalizeRecoveryCode(code.toLowerCase());
      final okFormat =
          RegExp(r'^[A-Z2-9]{4}(-[A-Z2-9]{4}){3}$').hasMatch(code);
      lines.add(posText('Recovery code format: @0', [okFormat ? posText('OK') : posText('BAD')]));
      lines.add(
        posText('Recovery code normalized length: @0', [normalized.length]),
      );
    } catch (e) {
      lines.add(posText('Recovery code FAILED: @0', [posError(e)]));
    }

    // 6) Password policy
    final weak = CryptoUtils.validatePasswordStrength('short');
    final strong = CryptoUtils.validatePasswordStrength('abcd1234');
    lines.add(
      posText('Password policy: weak rejected=@0, strong accepted=@1', [posText((weak != null).toString()), posText((strong == null).toString())]),
    );

    // 7) Cloud backup key derivation (only while unlocked)
    if (auth.unlocked) {
      try {
        final bk = await auth.backupKey();
        lines.add(posText('Cloud backup key derived: @0 bytes', [bk.length]));
      } catch (e) {
        lines.add(posText('Cloud backup key FAILED: @0', [posError(e)]));
      }
    } else {
      lines.add(posText('Cloud backup key: not available (locked)'));
    }

    if (mounted) {
      setState(() => testResult = lines.join('\n'));
    }
  }

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(posText('Safety Center'))),
    body:loading
      ?const Center(child:CircularProgressIndicator())
      :ListView(
        padding:QamvioUi.pagePadding,
        children:[
          QamvioPageIntro(
            title:'',
            subtitle:posText('Security status, business setup and local data protection.'),
            icon:Icons.shield_rounded,
          ),
          const SizedBox(height:16),
          Container(
            padding:const EdgeInsets.all(16),
            decoration:BoxDecoration(
              color:const Color(0xFFECFDF5),
              borderRadius:BorderRadius.circular(16),
              border:Border.all(color:const Color(0xFF86EFAC)),
            ),
            child:Column(
              crossAxisAlignment:CrossAxisAlignment.start,
              children:[
                Text(posText('🔒 Security Status'),style:TextStyle(fontWeight:FontWeight.w900,fontSize:19)),
                const SizedBox(height:12),
                Wrap(
                  spacing:8,
                  runSpacing:8,
                  children:[
                    _SecurityBadge('✓ SQLCipher',posText('Encrypted DB')),
                    _SecurityBadge('✓ PBKDF2-600k',posText('Password KDF')),
                    _SecurityBadge('✓ AES-GCM-256',posText('Cloud Backup')),
                    _SecurityBadge(posText('✓ Secure Storage'),posText('Key Wrapping')),
                  ],
                ),
                const SizedBox(height:12),
                FilledButton.icon(
                  onPressed:selfTest,
                  icon:const Icon(Icons.science_outlined),
                  label:Text(posText('Run Security Self-Test')),
                ),
                if(testResult.isNotEmpty) ...[
                  const SizedBox(height:10),
                  SelectableText(testResult),
                ],
              ],
            ),
          ),
          const SizedBox(height:14),
          Card(
            child:Padding(
              padding:const EdgeInsets.all(16),
              child:Column(
                crossAxisAlignment:CrossAxisAlignment.start,
                children:[
                  Text(posText('Business Settings'),style:TextStyle(fontWeight:FontWeight.w900,fontSize:18)),
                  const SizedBox(height:10),
                  _row(posText('Business Name'),settings['business_name']??posText('Not set')),
                  _row(posText('Phone'),settings['business_phone']??'—'),
                  _row(posText('Address'),settings['business_address']??'—'),
                  _row(posText('Currency'),settings['currency']??'AFN'),
                  _row(posText('Business Type'),settings['business_type']??posText('General')),
                  const SizedBox(height:12),
                  OutlinedButton.icon(
                    onPressed:editBusiness,
                    icon:const Icon(Icons.edit_outlined),
                    label:Text(posText('Edit Business Setup')),
                  ),
                  const Divider(height:24),
                  _row(posText('Opening Cash'),settings['opening_cash']??'0'),
                  _row(posText('Opening Date'),settings['opening_cash_date']??'—'),
                  const SizedBox(height:8),
                  OutlinedButton.icon(
                    onPressed:editOpeningCash,
                    icon:const Icon(Icons.account_balance_wallet_outlined),
                    label:Text(posText('Set Opening Cash')),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height:12),
          Card(
            child:ListTile(
              contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:8),
              leading:const CircleAvatar(
                radius:26,
                backgroundImage:AssetImage('assets/shah_faisal_safi.webp'),
              ),
              title:Text(posText('About QAMVIO POS'),
                style:TextStyle(fontWeight:FontWeight.w800)),
              subtitle:Text(posText('Founder, developer and contact details')),
              trailing:const Icon(Icons.arrow_forward_ios_rounded,size:16),
              onTap:()=>showPosAbout(context),
            ),
          ),
        ],
      ),
  );

  Widget _row(String label,String value)=>Padding(
    padding:const EdgeInsets.symmetric(vertical:4),
    child:Row(
      crossAxisAlignment:CrossAxisAlignment.start,
      children:[
        SizedBox(width:120,child:Text(label,style:const TextStyle(fontWeight:FontWeight.w700))),
        Expanded(child:Text(value)),
      ],
    ),
  );
}

class _SecurityBadge extends StatelessWidget {
  final String value;
  final String label;
  const _SecurityBadge(this.value,this.label);

  @override
  Widget build(BuildContext context)=>Container(
    width:145,
    padding:const EdgeInsets.all(10),
    decoration:BoxDecoration(
      color:Colors.white,
      borderRadius:BorderRadius.circular(10),
      border:Border.all(color:const Color(0xFF86EFAC)),
    ),
    child:Column(
      crossAxisAlignment:CrossAxisAlignment.start,
      children:[
        Text(value,style:const TextStyle(fontSize:12,fontWeight:FontWeight.w900,color:Color(0xFF065F46))),
        const SizedBox(height:2),
        Text(label,style:const TextStyle(fontSize:10,color:Color(0xFF64748B))),
      ],
    ),
  );
}
