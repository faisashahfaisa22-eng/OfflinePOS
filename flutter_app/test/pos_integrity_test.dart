import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:qamvio_pos/core/database/app_database.dart';
import 'package:qamvio_pos/core/database/business_balances.dart';

void main() {
  setUpAll(sqfliteFfiInit);
  late Database db;
  late AppDatabase app;
  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    addTearDown(db.close);
    app = await AppDatabase.forTests(db);
    await app.saveProduct(id: 'p', name: 'Test', stock: 2, unit: 'L');
    await db.insert('salesmen', {'id': 's', 'name': 'Sam', 'updated_at': 'x'});
  });

  Future<void> sell(String id, String number, double qty) => app.createSale(
    id: id, invoiceNo: number, salesmanId: 's', paid: 40,
    items: [{'product_id':'p', 'product_name':'Test', 'price':100, 'qty':qty}],
  );

  test('cash includes opening and invoice debt is counted once', () async {
    await db.insert('settings', {'key':'opening_cash','value':'1000','updated_at':'x'});
    await sell('a', 'One', 1);
    await app.saveExpense(id:'e', name:'Rent', amount:10);
    final result = await readBalances(db);
    expect(result.cash, 1030);
    expect(result.salesman, 60);
    await sell('a', 'One', 2);
    expect((await readBalances(db)).salesman, 160);
  });

  test('oversold edits and duplicates leave the prior invoice intact', () async {
    await sell('a', 'One', 1);
    await expectLater(sell('a', 'One', 3), throwsStateError);
    await expectLater(sell('b', ' one ', 1), throwsStateError);
    expect((await app.products()).single['stock'], 1);
    expect((await db.query('sales')).single['total'], 100);
    expect((await db.query('salesman_loans')).single['amount'], 60);
  });

  test('ordinary product edits retain medicine and unit fields', () async {
    await db.update('products', {
      'barcode':'123', 'category':'Pharmacy', 'batch_no':'B', 'expiry_date':'2030-01-01',
    });
    await app.saveProduct(id:'p',name:'Updated',stock:2);
    final row = (await app.products()).single;
    expect(row['name'], 'Updated');
    expect(row['unit'], 'L');
    expect(row['barcode'], '123');
    expect(row['category'], 'Pharmacy');
    expect(row['batch_no'], 'B');
    expect(row['expiry_date'], '2030-01-01');
  });

  test('failed shift insert rolls back invoice, meter and both stocks', () async {
    await app.saveFuelTank(id:'t',name:'Tank',productId:'p',capacity:10,openingLiters:2);
    await app.saveFuelNozzle(id:'n',tankId:'t',name:'Nozzle',openingMeter:0);
    await db.execute("CREATE TRIGGER fail_shift BEFORE INSERT ON fuel_shifts "
        "BEGIN SELECT RAISE(ABORT,'simulated failure'); END");
    Future<void> shift() => app.createFuelShift(id:'f', nozzleId:'n',
        openingMeter:0, closingMeter:1, pricePerLiter:10, cashReceived:10);
    await expectLater(shift(), throwsA(isA<DatabaseException>()));
    expect(await db.query('sales'), isEmpty);
    expect((await app.products()).single['stock'], 2);
    expect((await db.query('fuel_tanks')).single['current_stock'], 2);
    expect((await db.query('fuel_nozzles')).single['meter_reading'], 0);
    await db.execute('DROP TRIGGER fail_shift');
    await shift();
    expect((await app.products()).single['stock'], 1);
    expect((await db.query('fuel_tanks')).single['current_stock'], 1);
  });
}
