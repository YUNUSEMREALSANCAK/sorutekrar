import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';
import 'image_storage.dart';

/// Tamamen cihaz içi SQLite; sunucu veya giriş yok.
class DatabaseService {
  DatabaseService._();

  static final DatabaseService instance = DatabaseService._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, 'sorutekrar.db');
    return openDatabase(
      path,
      version: 3,
      onCreate: (db, version) async {
        await db.execute('PRAGMA foreign_keys = ON');
        await db.execute('''
          CREATE TABLE categories (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL UNIQUE,
            createdAt INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE photos (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            categoryId INTEGER NOT NULL,
            fileName TEXT NOT NULL,
            createdAt INTEGER NOT NULL,
            isSaved INTEGER NOT NULL DEFAULT 0,
            fileHash TEXT,
            FOREIGN KEY (categoryId) REFERENCES categories (id) ON DELETE CASCADE
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_photos_category ON photos (categoryId)',
        );
        await db.execute(
          'CREATE INDEX idx_photos_hash ON photos (categoryId, fileHash)',
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE photos ADD COLUMN isSaved INTEGER NOT NULL DEFAULT 0',
          );
        }
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE photos ADD COLUMN fileHash TEXT');
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_photos_hash ON photos (categoryId, fileHash)',
          );
        }
      },
      onOpen: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  // ── Categories ────────────────────────────────────────────────────────────

  Future<List<Category>> getCategories() async {
    final db = await database;
    final rows = await db.query('categories', orderBy: 'createdAt ASC');
    return rows
        .map(
          (r) => Category(
            id: r['id']! as int,
            name: r['name']! as String,
            createdAt: r['createdAt']! as int,
          ),
        )
        .toList();
  }

  Future<int> insertCategory(String name) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    return db.insert('categories', {
      'name': name.trim(),
      'createdAt': now,
    });
  }

  Future<void> deleteCategory(int id) async {
    final db = await database;
    final names = await db.query(
      'photos',
      columns: ['fileName'],
      where: 'categoryId = ?',
      whereArgs: [id],
    );
    for (final row in names) {
      await ImageStorage.instance.deleteFile(row['fileName']! as String);
    }
    await db.delete('photos', where: 'categoryId = ?', whereArgs: [id]);
    await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> countPhotosInCategory(int categoryId) async {
    final db = await database;
    final r = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM photos WHERE categoryId = ?',
      [categoryId],
    );
    return Sqflite.firstIntValue(r) ?? 0;
  }

  Future<int> countAllPhotos() async {
    final db = await database;
    final r = await db.rawQuery('SELECT COUNT(*) AS c FROM photos');
    return Sqflite.firstIntValue(r) ?? 0;
  }

  Future<Category?> categoryById(int id) async {
    final db = await database;
    final rows = await db.query(
      'categories',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    return Category(
      id: r['id']! as int,
      name: r['name']! as String,
      createdAt: r['createdAt']! as int,
    );
  }

  // ── Photos ────────────────────────────────────────────────────────────────

  Future<List<PhotoEntry>> photosForCategory(int categoryId) async {
    final db = await database;
    final rows = await db.query(
      'photos',
      where: 'categoryId = ?',
      whereArgs: [categoryId],
      orderBy: 'createdAt DESC',
    );
    return _mapPhotos(rows);
  }

  Future<List<PhotoEntry>> allPhotos() async {
    final db = await database;
    final rows = await db.query('photos', orderBy: 'createdAt DESC');
    return _mapPhotos(rows);
  }

  Future<List<PhotoEntry>> savedPhotos() async {
    final db = await database;
    final rows = await db.query(
      'photos',
      where: 'isSaved = 1',
      orderBy: 'createdAt DESC',
    );
    return _mapPhotos(rows);
  }

  Future<int> countSavedPhotos() async {
    final db = await database;
    final r = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM photos WHERE isSaved = 1',
    );
    return Sqflite.firstIntValue(r) ?? 0;
  }

  Future<void> toggleSaved(int photoId, {required bool saved}) async {
    final db = await database;
    await db.update(
      'photos',
      {'isSaved': saved ? 1 : 0},
      where: 'id = ?',
      whereArgs: [photoId],
    );
  }

  List<PhotoEntry> _mapPhotos(List<Map<String, Object?>> rows) {
    return rows
        .map(
          (r) => PhotoEntry(
            id: r['id']! as int,
            categoryId: r['categoryId']! as int,
            fileName: r['fileName']! as String,
            createdAt: r['createdAt']! as int,
            isSaved: (r['isSaved'] as int? ?? 0) == 1,
          ),
        )
        .toList();
  }

  /// Hash ile aynı kategoride daha önce eklenmiş bir fotoğraf var mı?
  Future<bool> photoExistsByHash(int categoryId, String hash) async {
    final db = await database;
    final r = await db.query(
      'photos',
      columns: ['id'],
      where: 'categoryId = ? AND fileHash = ?',
      whereArgs: [categoryId, hash],
      limit: 1,
    );
    return r.isNotEmpty;
  }

  /// Hash ile başka kategorilerde bulunan kategori adlarını döndürür.
  /// [excludeCategoryId] mevcut kategori — bu kategori sonuçlara dahil edilmez.
  Future<List<String>> otherCategoriesContainingHash(
    int excludeCategoryId,
    String hash,
  ) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT DISTINCT c.name
      FROM photos p
      JOIN categories c ON c.id = p.categoryId
      WHERE p.fileHash = ? AND p.categoryId != ?
      ORDER BY c.name ASC
      ''',
      [hash, excludeCategoryId],
    );
    return rows.map((r) => r['name']! as String).toList();
  }

  Future<int> insertPhoto({
    required int categoryId,
    required String fileName,
    String? fileHash,
  }) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    return db.insert('photos', {
      'categoryId': categoryId,
      'fileName': fileName,
      'createdAt': now,
      'isSaved': 0,
      'fileHash': fileHash,
    });
  }

  Future<void> deletePhoto(int id) async {
    final db = await database;
    final rows = await db.query(
      'photos',
      columns: ['fileName'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;
    await ImageStorage.instance.deleteFile(rows.first['fileName']! as String);
    await db.delete('photos', where: 'id = ?', whereArgs: [id]);
  }

  /// Birden fazla fotoğrafı tek seferde sil (dosyaları da kaldırır).
  Future<void> deletePhotos(List<int> ids) async {
    if (ids.isEmpty) return;
    final db = await database;
    final placeholders = ids.map((_) => '?').join(',');
    final rows = await db.rawQuery(
      'SELECT fileName FROM photos WHERE id IN ($placeholders)',
      ids,
    );
    for (final row in rows) {
      await ImageStorage.instance.deleteFile(row['fileName']! as String);
    }
    await db.rawDelete(
      'DELETE FROM photos WHERE id IN ($placeholders)',
      ids,
    );
  }

  /// Birden fazla fotoğrafı kaydedilenlerden toplu kaldır (dosyaları silmez).
  Future<void> unsavePhotos(List<int> ids) async {
    if (ids.isEmpty) return;
    final db = await database;
    final placeholders = ids.map((_) => '?').join(',');
    await db.rawUpdate(
      'UPDATE photos SET isSaved = 0 WHERE id IN ($placeholders)',
      ids,
    );
  }
}
