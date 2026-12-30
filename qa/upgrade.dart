import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/security/local_auth_service.dart';
import 'core/database/app_database.dart';
import 'core/cloud/cloud_backup_service.dart';

void check(bool ok, String msg) {
  if (!ok) throw StateError(msg);
  debugPrint('QA_PASS $msg');
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.shrink());
  const phase = String.fromEnvironment('PHASE');
  const email = 'upgrade@example.com';
  const pass = 'LocalOnly9!Test482';
  final auth = LocalAuthService.instance;
  final app = AppDatabase.instance;
  try {
    await auth.load();
    if (phase == 'old') {
      await auth.createFirstAccount(email, pass);
      await app.saveProduct(id:'p',name:'Sample',stock:5,price:30);
      await app.createSale(id:'s',invoiceNo:'CI-001',paid:60,items:[
        {'product_id':'p','product_name':'Sample','qty':2,'price':30}
      ]);
    } else {
      await auth.login(email, pass);
    }
    final db = await app.database;
    check((await app.products()).single['stock']==3,'stock');
    check((await db.query('sales')).single['total']==60,'invoice');
    if (phase == 'candidate') {
      await Supabase.initialize(url:'http://127.0.0.1:54321',
        publishableKey:const String.fromEnvironment('LOCAL_KEY'));
      final client=Supabase.instance.client;
      await client.auth.signUp(email:email,password:pass);
      if(client.auth.currentSession==null) {
        await client.auth.signInWithPassword(email:email,password:pass);
      }
      final cloud=CloudBackupService.instance;
      await cloud.backupNow();
      await cloud.prepareBackupFile();
      await app.saveExpense(id:'e',name:'Sample rent',amount:9);
      await cloud.backupNow();
      bool refused=false;
      try { await cloud.uploadPendingFile(); } on StateError catch(e) {
        refused=e.toString().contains('newer');
      }
      check(refused,'older pending backup rejected');
      await app.saveExpense(id:'second',name:'Second',amount:5);
      check(await cloud.restoreLatest(loginId:email,secret:pass),'restore');
      check((await db.query('expenses')).single['amount']==9,'latest snapshot preserved');
      check((await app.products()).single['stock']==3,'restored stock');
      check((await db.rawQuery('PRAGMA foreign_key_check')).isEmpty,'foreign keys');
    }
    await app.lock();
    debugPrint('QA_OK_$phase');
  } catch(e,stack) {
    debugPrint('QA_ERROR $e $stack');
  }
}
