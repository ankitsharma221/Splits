import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:path/path.dart';
import '../../models/day_note.dart';
import '../../models/payment.dart';
import '../../models/split.dart';
import '../../models/split_member.dart';

class AppDatabase {
  static final AppDatabase instance = AppDatabase._internal();
  static Database? _db;

  AppDatabase._internal();

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDatabase();
    return _db!;
  }

  Future<Database> _initDatabase() async {
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
    }
    final dbPath = await getDatabasesPath();
    return open(join(dbPath, 'splitsnap.db'));
  }

  /// Opens the database at [path], creating or upgrading it as needed.
  @visibleForTesting
  Future<Database> open(String path) => openDatabase(
        path,
        version: 2,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
        onUpgrade: (db, oldVersion, _) async {
          if (oldVersion < 2) await _createMemory(db);
        },
      );

  /// Closes the database so the next call opens it afresh.
  @visibleForTesting
  Future<void> reset() async {
    await _db?.close();
    _db = null;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE splits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount REAL NOT NULL,
        merchant TEXT NOT NULL,
        bank_name TEXT,
        upi_ref TEXT,
        note TEXT,
        category TEXT,
        latitude REAL,
        longitude REAL,
        location_name TEXT,
        wifi_name TEXT,
        photo_path TEXT,
        is_complete INTEGER NOT NULL DEFAULT 0,
        is_settled INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE split_members (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        split_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        phone TEXT,
        amount_owed REAL NOT NULL,
        is_settled INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (split_id) REFERENCES splits (id) ON DELETE CASCADE
      )
    ''');

    await _createMemory(db);
  }

  Future<void> _createMemory(Database db) async {
    await db.execute('''
      CREATE TABLE payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount REAL NOT NULL,
        payee_name TEXT,
        payee_vpa TEXT,
        item TEXT,
        tag TEXT,
        latitude REAL,
        longitude REAL,
        location_name TEXT,
        shop_photo TEXT,
        item_photo TEXT,
        status TEXT NOT NULL,
        source TEXT NOT NULL,
        split_id INTEGER,
        sms_id INTEGER UNIQUE,
        paid_at TEXT NOT NULL,
        FOREIGN KEY (split_id) REFERENCES splits (id) ON DELETE SET NULL
      )
    ''');
    await db.execute('CREATE INDEX payments_paid_at ON payments (paid_at)');
    await db.execute(
        'CREATE TABLE shops (vpa TEXT PRIMARY KEY, nickname TEXT NOT NULL)');
    await db.execute(
        'CREATE TABLE day_notes (day TEXT PRIMARY KEY, note TEXT NOT NULL)');
    await db.execute('''
      CREATE TABLE day_people (
        day TEXT NOT NULL,
        name TEXT NOT NULL,
        phone TEXT,
        PRIMARY KEY (day, name)
      )
    ''');
  }

  // ─── Payments ─────────────────────────────────────────────────────────────

  Future<int> insertPayment(Payment payment) async {
    final db = await database;
    return db.insert('payments', payment.toMap());
  }

  Future<List<Payment>> getAllPayments() async {
    final db = await database;
    final maps = await db.rawQuery('''
      SELECT payments.*, shops.nickname
      FROM payments LEFT JOIN shops ON shops.vpa = payments.payee_vpa
      ORDER BY paid_at
    ''');
    return maps.map(Payment.fromMap).toList();
  }

  /// Changes only [fields] (column → value). The location, the photos and the
  /// user's own edits arrive at different times, so writing the whole row
  /// back would let one overwrite another.
  Future<void> updatePaymentFields(int id, Map<String, Object?> fields) async {
    if (fields.isEmpty) return;
    final db = await database;
    await db.update('payments', fields, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deletePayment(int id) async {
    final db = await database;
    await db.delete('payments', where: 'id = ?', whereArgs: [id]);
  }

  /// Remembers what the user calls a shop; an empty [nickname] forgets it.
  Future<void> nameShop(String vpa, String nickname) async {
    final db = await database;
    if (nickname.isEmpty) {
      await db.delete('shops', where: 'vpa = ?', whereArgs: [vpa]);
    } else {
      await db.insert('shops', {'vpa': vpa, 'nickname': nickname},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  // ─── Days ─────────────────────────────────────────────────────────────────

  Future<List<DayNote>> getAllDayNotes() async {
    final db = await database;
    final notes = {
      for (final m in await db.query('day_notes'))
        m['day'] as String: m['note'] as String,
    };
    final people = <String, List<Person>>{};
    for (final m in await db.query('day_people', orderBy: 'rowid')) {
      (people[m['day'] as String] ??= []).add(
          Person(name: m['name'] as String, phone: m['phone'] as String?));
    }
    return [
      for (final day in {...notes.keys, ...people.keys})
        DayNote(
          day: DateTime.parse(day),
          note: notes[day] ?? '',
          people: people[day] ?? const [],
        ),
    ];
  }

  Future<void> saveDayNote(DayNote note) async {
    final db = await database;
    final day = note.key;
    await db.transaction((txn) async {
      await txn.delete('day_notes', where: 'day = ?', whereArgs: [day]);
      await txn.delete('day_people', where: 'day = ?', whereArgs: [day]);
      if (note.note.isNotEmpty) {
        await txn.insert('day_notes', {'day': day, 'note': note.note});
      }
      for (final p in note.people) {
        await txn.insert(
            'day_people', {'day': day, 'name': p.name, 'phone': p.phone},
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  // ─── Splits ───────────────────────────────────────────────────────────────

  Future<List<Split>> getAllSplits() async {
    final db = await database;
    final maps = await db.query('splits', orderBy: 'created_at DESC');
    return maps.map((m) => Split.fromMap(m)).toList();
  }

  Future<void> deleteSplit(int id) async {
    final db = await database;
    await db.delete('splits', where: 'id = ?', whereArgs: [id]);
  }

  // ─── Split Members ─────────────────────────────────────────────────────────

  /// Saves a split, who owes what, and which payments it covers, together.
  Future<int> saveSplit(
      Split split, List<SplitMember> members, List<int> paymentIds) async {
    final db = await database;
    return db.transaction((txn) async {
      int id;
      if (split.id == null) {
        id = await txn.insert('splits', split.toMap());
      } else {
        id = split.id!;
        await txn.update('splits', split.toMap(),
            where: 'id = ?', whereArgs: [id]);
        await txn
            .delete('split_members', where: 'split_id = ?', whereArgs: [id]);
        await txn.update('payments', {'split_id': null},
            where: 'split_id = ?', whereArgs: [id]);
      }
      for (final m in members) {
        await txn.insert('split_members', {
          ...m.toMap(),
          'id': null,
          'split_id': id,
        });
      }
      for (final paymentId in paymentIds) {
        await txn.update('payments', {'split_id': id},
            where: 'id = ?', whereArgs: [paymentId]);
      }
      return id;
    });
  }

  Future<List<SplitMember>> getAllMembers() async {
    final db = await database;
    final maps = await db.query('split_members', orderBy: 'id');
    return maps.map(SplitMember.fromMap).toList();
  }

  /// Marks members paid (or not), then settles each split whose members have
  /// all paid.
  Future<void> setMembersSettled(List<int> memberIds, bool settled) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final id in memberIds) {
        await txn.update('split_members', {'is_settled': settled ? 1 : 0},
            where: 'id = ?', whereArgs: [id]);
      }
      await txn.execute('''
        UPDATE splits SET is_settled = CASE WHEN
          EXISTS (SELECT 1 FROM split_members m WHERE m.split_id = splits.id)
          AND NOT EXISTS (SELECT 1 FROM split_members m
                          WHERE m.split_id = splits.id AND m.is_settled = 0)
        THEN 1 ELSE 0 END
      ''');
    });
  }

  // ─── Backup ───────────────────────────────────────────────────────────────

  /// In an order that keeps foreign keys valid while restoring.
  static const _tables = [
    'splits',
    'split_members',
    'payments',
    'shops',
    'day_notes',
    'day_people',
  ];

  Future<Map<String, List<Map<String, Object?>>>> exportAll() async {
    final db = await database;
    return {for (final t in _tables) t: await db.query(t)};
  }

  /// Replaces everything with [data]. All or nothing: if any row is bad, the
  /// current data stays as it was.
  Future<void> importAll(Map<String, dynamic> data) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in _tables.reversed) {
        await txn.delete(t);
      }
      for (final t in _tables) {
        for (final row in data[t] as List? ?? const []) {
          await txn.insert(t, Map<String, Object?>.from(row as Map));
        }
      }
    });
  }
}
