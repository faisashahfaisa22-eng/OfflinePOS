import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart'
    show SecretBoxAuthenticationError;
import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common/utils/utils.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;

import '../database/app_database.dart';
import '../security/crypto_utils.dart';
import '../security/local_auth_service.dart';
import 'pending_backup_store.dart' as pending_store;

class CloudBackupService {
  static final instance = CloudBackupService._();
  CloudBackupService._();

  static const _tables = <String>[
    'products',
    'customers',
    'suppliers',
    'salesmen',
    'sales',
    'sale_items',
    'expenses',
    'purchases',
    'purchase_items',
    'customer_loans',
    'salesman_loans',
    'supplier_transactions',
    'capital',
    'stock_adjustments',
    'fuel_tanks',
    'fuel_nozzles',
    'fuel_shifts',
    'fuel_closings',
    'recycle_bin',
    'users',
    'settings',
    'legacy_archives',
    'migration_state',
  ];

  static const _deleteOrder = <String>[
    'sale_items',
    'purchase_items',
    'stock_adjustments',
    'fuel_shifts',
    'fuel_closings',
    'fuel_nozzles',
    'customer_loans',
    'salesman_loans',
    'supplier_transactions',
    'sales',
    'purchases',
    'expenses',
    'capital',
    'recycle_bin',
    'fuel_tanks',
    'customers',
    'suppliers',
    'salesmen',
    'products',
    'users',
    'settings',
    'legacy_archives',
    'migration_state',
  ];

  static const _insertOrder = <String>[
    'products',
    'salesmen',
    'customers',
    'suppliers',
    'fuel_tanks',
    'fuel_nozzles',
    'sales',
    'sale_items',
    'purchases',
    'purchase_items',
    'customer_loans',
    'salesman_loans',
    'supplier_transactions',
    'expenses',
    'capital',
    'stock_adjustments',
    'fuel_shifts',
    'fuel_closings',
    'recycle_bin',
    'users',
    'settings',
    'legacy_archives',
    'migration_state',
  ];

  /// Builds one internally consistent snapshot of the local database.
  ///
  /// A transaction is used for the reads so a sale/purchase cannot be captured
  /// half-way through while its related rows are still changing.
  Future<Map<String, dynamic>> snapshot() async {
    final Database db = await AppDatabase.instance.database;

    final data = await db.transaction<Map<String, dynamic>>((txn) async {
      final result = <String, dynamic>{};
      for (final table in _tables) {
        result[table] = await txn.query(table);
      }
      return result;
    });

    return {
      'format': 1,
      'app': 'QAMVIO POS Flutter',
      'created_at': DateTime.now().toUtc().toIso8601String(),
      'data': data,
    };
  }

  /// Encrypted envelope (format 2).
  ///
  /// Business data is AES-GCM encrypted with a sub-key derived from the local
  /// database key. Only wrapped key material is stored beside the ciphertext so
  /// a backup can be unlocked with an account password or recovery code.
  /// Plain business data never leaves the device.
  Future<Map<String, dynamic>> encryptedEnvelope() async {
    final auth = LocalAuthService.instance;
    if (!auth.unlocked) {
      throw const AuthException('Sign in first.');
    }

    final key = await auth.backupKey();
    final plain = utf8.encode(jsonEncode(await snapshot()));
    final box = await CryptoUtils.encryptBox(plain, key);

    return {
      'format': 2,
      'app': 'QAMVIO POS Flutter',
      'enc': 'aes-gcm-256',
      'created_at': DateTime.now().toUtc().toIso8601String(),
      'auth_users': [
        for (final u in auth.users)
          {
            'id': u.id,
            'loginId': u.loginId,
            'role': u.role.label,
            'salesmanId': u.salesmanId,
            'active': u.active,
            'createdAt': u.createdAt,
            'kekSalt': u.kekSalt,
            'wdekPw': u.wdekPw,
            'recSalt': u.recSalt,
            'wdekRec': u.wdekRec,
          },
      ],
      'iv': box['iv'],
      'ct': box['ct'],
    };
  }

  /// Called while the app is unlocked. The background worker cannot open the
  /// encrypted database, so it uploads this already-encrypted pending file.
  Future<void> prepareBackupFile() async {
    if (!LocalAuthService.instance.unlocked) return;

    final env = await encryptedEnvelope();
    await pending_store.writePendingBackup(jsonEncode(env));
  }

  Future<bool> uploadPendingFile() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return false;

    final stored = await pending_store.readPendingBackup();
    if (stored == null || stored.isEmpty) return false;

    final raw = jsonDecode(stored);
    if (raw is! Map) {
      throw const FormatException('Invalid pending QAMVIO backup file.');
    }

    final payload = Map<String, dynamic>.from(raw);
    _validateEnvelopeForUpload(payload);

    await _upload(client, user.id, payload);

    // This is a pending queue item, not a long-term local archive.
    await pending_store.deletePendingBackup();
    return true;
  }

  void _validateEnvelopeForUpload(Map<String, dynamic> payload) {
    if (payload['app'] != 'QAMVIO POS Flutter' ||
        payload['format'] != 2 ||
        payload['enc'] != 'aes-gcm-256' ||
        payload['iv'] is! String ||
        payload['ct'] is! String ||
        payload['auth_users'] is! List) {
      throw const FormatException('Invalid encrypted QAMVIO backup envelope.');
    }
  }

  Future<void> _upload(
    SupabaseClient client,
    String userId,
    Map<String, dynamic> payload,
  ) async {
    // A queued background snapshot may be older than a newer foreground
    // backup. Never knowingly replace the newer cloud copy with stale data.
    final incomingCreatedAt = DateTime.tryParse(payload['created_at']?.toString() ?? '');
    if (incomingCreatedAt == null) {
      throw const FormatException('Backup timestamp is missing or invalid.');
    }
    final current = await client
        .from('qamvio_flutter_backups')
        .select('payload')
        .eq('user_id', userId)
        .maybeSingle();
    if (current != null && current['payload'] is Map) {
      final currentPayload = Map<String, dynamic>.from(current['payload'] as Map);
      final currentCreatedAt = DateTime.tryParse(currentPayload['created_at']?.toString() ?? '');
      if (currentCreatedAt != null && !incomingCreatedAt.isAfter(currentCreatedAt)) {
        return;
      }
    }
    await client.from('qamvio_flutter_backups').upsert(
      {
        'user_id': userId,
        'payload': payload,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'user_id',
    );
  }

  Future<void> backupNow() async {
    if (!LocalAuthService.instance.isAdmin) throw StateError('Only the Admin account can create cloud backups.');
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      throw const AuthException(
        'Connect your cloud account first (Cloud & Backup > Cloud account).',
      );
    }

    await _upload(client, user.id, await encryptedEnvelope());
  }

  /// Restores the latest cloud backup transactionally.
  ///
  /// [loginId] + [secret] are credentials for an account that existed when the
  /// backup was made. [secretIsRecoveryCode] selects password vs recovery code.
  Future<bool> restoreLatest({
    required String loginId,
    required String secret,
    bool secretIsRecoveryCode = false,
  }) async {
    if (!LocalAuthService.instance.isAdmin) throw StateError('Only the Admin account can restore cloud backups.');
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return false;

    final row = await client
        .from('qamvio_flutter_backups')
        .select('payload')
        .eq('user_id', user.id)
        .maybeSingle();

    if (row == null) return false;

    final rawPayload = row['payload'];
    if (rawPayload is! Map) {
      throw const FormatException('QAMVIO cloud backup payload is invalid.');
    }

    var payload = Map<String, dynamic>.from(rawPayload);

    if (payload['app'] != 'QAMVIO POS Flutter') {
      throw const FormatException(
        'Unsupported QAMVIO Flutter backup format.',
      );
    }

    if (payload['format'] == 2) {
      payload = await _decryptEnvelope(
        payload,
        loginId,
        secret,
        secretIsRecoveryCode,
      );
    } else {
      // Format 1 stored business records in plaintext and is not accepted for
      // automatic restore. Keep the encrypted format-2 path only.
      throw const FormatException(
        'This backup uses an insecure legacy plaintext format. Restore is blocked; contact support for a secure migration.',
      );
    }

    // Preserve the current local database in the encrypted pending-backup
    // queue before any destructive restore transaction begins.
    // This is a local rollback snapshot, not a background-upload queue item.
    // Keeping the stores separate prevents the pre-restore data from later
    // being uploaded as if it were the latest business state.
    final preRestore = await encryptedEnvelope();
    await pending_store.writePreRestoreBackup(jsonEncode(preRestore));
    await _applyDecryptedPayload(payload);
    return true;
  }

  /// Restores the encrypted local snapshot captured immediately before
  /// the most recent cloud restore. The snapshot is retained if decryption or
  /// database replacement fails, and deleted only after a successful rollback.
  Future<bool> restorePreRestore({
    required String loginId,
    required String secret,
    bool secretIsRecoveryCode = false,
  }) async {
    if (!LocalAuthService.instance.isAdmin) {
      throw StateError('Only the Admin account can roll back a restore.');
    }
    final stored = await pending_store.readPreRestoreBackup();
    if (stored == null || stored.isEmpty) return false;
    final raw = jsonDecode(stored);
    if (raw is! Map) {
      throw const FormatException('The local pre-restore snapshot is invalid.');
    }
    final envelope = Map<String, dynamic>.from(raw);
    if (envelope['app'] != 'QAMVIO POS Flutter' || envelope['format'] != 2) {
      throw const FormatException('The local pre-restore snapshot format is not supported.');
    }
    final payload = await _decryptEnvelope(
      envelope,
      loginId,
      secret,
      secretIsRecoveryCode,
    );
    await _applyDecryptedPayload(payload);
    await pending_store.deletePreRestoreBackup();
    return true;
  }

  /// Validates [payload] and replaces every business table with its data in a
  /// single transaction (all or nothing).
  Future<void> _applyDecryptedPayload(Map<String, dynamic> payload) async {
    final rawData = payload['data'];
    if (rawData is! Map) {
      throw const FormatException(
        'QAMVIO Flutter backup is missing table data.',
      );
    }

    final data = Map<String, dynamic>.from(rawData);

    // Compatibility with older Flutter backups created before these tables
    // existed.
    data.putIfAbsent('salesman_loans', () => <dynamic>[]);
    for (final table in [
      'capital',
      'stock_adjustments',
      'fuel_closings',
      'recycle_bin',
    ]) {
      data.putIfAbsent(table, () => <dynamic>[]);
    }

    for (final table in _tables) {
      if (data[table] is! List) {
        throw FormatException(
          'QAMVIO Flutter backup is incomplete: $table.',
        );
      }
    }

    final db = await AppDatabase.instance.database;

    // All destructive work is inside one transaction. Any malformed row,
    // foreign-key failure, duplicate key or row-count mismatch rolls back the
    // entire restore instead of leaving a half-restored database.
    await db.transaction((txn) async {
      for (final table in _deleteOrder) {
        await txn.delete(table);
      }

      for (final table in _insertOrder) {
        final rows = data[table] as List;

        for (final raw in rows) {
          if (raw is! Map) {
            throw FormatException(
              'Invalid row in backup table $table.',
            );
          }

          await txn.insert(
            table,
            Map<String, Object?>.from(raw),
            // The database was cleared above; duplicates indicate a malformed
            // backup and should fail rather than silently replacing rows.
            conflictAlgorithm: ConflictAlgorithm.abort,
          );
        }
      }

      for (final table in _tables) {
        final expected = (data[table] as List).length;
        final actual = firstIntValue(
              await txn.rawQuery('SELECT COUNT(*) FROM $table'),
            ) ??
            0;

        if (actual != expected) {
          throw StateError(
            'Restore validation failed for $table: '
            'expected $expected, found $actual.',
          );
        }
      }
    });
  }

  /// Fresh install (no accounts on this device): downloads the latest backup of
  /// the already signed-in cloud account, unwraps the data key with [password],
  /// re-creates every account from the backup (passwords unchanged), restores
  /// the business data and signs the user in. Returns false when the cloud
  /// account has no backup.
  Future<bool> restoreFreshInstall({
    required String loginId,
    required String password,
  }) async {
    final auth = LocalAuthService.instance;
    if (auth.hasAccounts) {
      throw const AuthException('An account already exists on this device.');
    }

    final client = Supabase.instance.client;
    final cloudUser = client.auth.currentUser;
    if (cloudUser == null) return false;

    final row = await client
        .from('qamvio_flutter_backups')
        .select('payload')
        .eq('user_id', cloudUser.id)
        .maybeSingle();
    if (row == null) return false;

    final raw = row['payload'];
    if (raw is! Map) {
      throw const FormatException('QAMVIO cloud backup payload is invalid.');
    }
    final env = Map<String, dynamic>.from(raw);
    if (env['app'] != 'QAMVIO POS Flutter' || env['format'] != 2) {
      throw const FormatException(
        'This cloud backup was made by an older version and cannot restore accounts.',
      );
    }

    final rawUsers = env['auth_users'];
    if (rawUsers is! List || rawUsers.isEmpty) {
      throw const FormatException(
        'QAMVIO Flutter backup is missing user keys (auth_users).',
      );
    }
    final entries = <Map<String, dynamic>>[
      for (final e in rawUsers)
        if (e is Map) Map<String, dynamic>.from(e),
    ];

    final id = LocalAuthService.normalizeLoginId(loginId);
    final mine = entries.where((u) => u['loginId'] == id);
    if (mine.isEmpty) {
      throw const AuthException('This account is not part of the cloud backup.');
    }
    final u = mine.first;

    final iv = env['iv'];
    final ct = env['ct'];
    final salt = u['kekSalt'];
    final wrapped = u['wdekPw'];
    if (iv is! String || ct is! String || salt is! String || wrapped is! Map) {
      throw const FormatException('QAMVIO Flutter backup key material is incomplete.');
    }

    Uint8List dek;
    Map<String, dynamic> payload;
    try {
      final kek = await CryptoUtils.deriveKey(password, salt);
      dek = await CryptoUtils.decryptBox(Map<String, dynamic>.from(wrapped), kek);
      final key = await CryptoUtils.deriveBackupKey(dek);
      final plain = await CryptoUtils.decryptBox({'iv': iv, 'ct': ct}, key);
      final decoded = jsonDecode(utf8.decode(plain));
      if (decoded is! Map) {
        throw const FormatException('Decrypted QAMVIO backup payload is invalid.');
      }
      payload = Map<String, dynamic>.from(decoded);
    } on SecretBoxAuthenticationError {
      throw const AuthException('Wrong password for this account.');
    }

    await auth.installBackedUpAccounts(entries: entries, dek: dek);
    try {
      await _applyDecryptedPayload(payload);
    } catch (_) {
      await auth.discardRestoredAccounts();
      rethrow;
    }
    auth.completeRestoredSignIn(id);
    return true;
  }

  Future<Map<String, dynamic>> _decryptEnvelope(
    Map<String, dynamic> env,
    String loginRaw,
    String secret,
    bool isRecovery,
  ) async {
    final id = LocalAuthService.normalizeLoginId(loginRaw);

    final rawUsers = env['auth_users'];
    if (rawUsers is! List || rawUsers.isEmpty) {
      throw const FormatException(
        'QAMVIO Flutter backup is missing user keys (auth_users).',
      );
    }

    final users = rawUsers.map((entry) {
      if (entry is! Map) {
        throw const FormatException(
          'Invalid auth_users entry in cloud backup.',
        );
      }
      return Map<String, dynamic>.from(entry);
    });

    final match = users.where((u) => u['loginId'] == id);
    if (match.isEmpty) {
      throw const AuthException(
        'This account is not part of the cloud backup.',
      );
    }

    final u = match.first;
    final salt = isRecovery ? u['recSalt'] : u['kekSalt'];
    final wrappedRaw = isRecovery ? u['wdekRec'] : u['wdekPw'];

    if (salt is! String || wrappedRaw is! Map) {
      throw const FormatException(
        'QAMVIO Flutter backup user key material is incomplete.',
      );
    }

    final iv = env['iv'];
    final ct = env['ct'];
    if (iv is! String || ct is! String) {
      throw const FormatException(
        'QAMVIO Flutter backup ciphertext is missing.',
      );
    }

    try {
      final kek = await CryptoUtils.deriveKey(
        isRecovery
            ? CryptoUtils.normalizeRecoveryCode(secret)
            : secret,
        salt,
      );

      final wrapped = Map<String, dynamic>.from(wrappedRaw);
      final dek = await CryptoUtils.decryptBox(wrapped, kek);
      final key = await CryptoUtils.deriveBackupKey(dek);
      final plain = await CryptoUtils.decryptBox(
        {'iv': iv, 'ct': ct},
        key,
      );

      final decoded = jsonDecode(utf8.decode(plain));
      if (decoded is! Map) {
        throw const FormatException(
          'Decrypted QAMVIO backup payload is invalid.',
        );
      }

      return Map<String, dynamic>.from(decoded);
    } on SecretBoxAuthenticationError {
      throw const AuthException(
        'Wrong password or recovery code for this backup.',
      );
    }
  }

  String encodeSnapshot(Map<String, dynamic> value) => jsonEncode(value);
}
