import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../models/saved_movie.dart';

abstract interface class WatchlistRepository {
  Future<List<SavedMovie>> load(String uid);
  Future<void> add(String uid, SavedMovie entry);
  Future<void> update(String uid, SavedMovie entry);
  Future<void> remove(String uid, int movieId);
}

class SqliteWatchlistRepository implements WatchlistRepository {
  SqliteWatchlistRepository({this.databaseName = 'cs310_watchlist.db'});

  final String databaseName;
  static const _table = 'saved_movies';
  static const _item = 'user_id = ? AND movie_id = ?';
  Future<Database>? _openingDatabase;

  Future<Database> _open() async {
    final opening = _openingDatabase ??= _createDatabase();
    try {
      return await opening;
    } catch (_) {
      // A later Retry can attempt to open the database again.
      if (identical(_openingDatabase, opening)) _openingDatabase = null;
      rethrow;
    }
  }

  Future<Database> _createDatabase() async {
    final directory = await getDatabasesPath();
    return openDatabase(
      path.join(directory, databaseName),
      version: 1,
      onCreate: (db, version) => db.execute('''
        CREATE TABLE $_table (
          user_id TEXT NOT NULL,
          movie_id INTEGER NOT NULL,
          title TEXT NOT NULL,
          genre TEXT,
          release_year INTEGER,
          score REAL,
          overview TEXT,
          poster_path TEXT,
          watched INTEGER NOT NULL DEFAULT 0,
          rating INTEGER CHECK(rating BETWEEN 1 AND 5),
          PRIMARY KEY (user_id, movie_id)
        )
      '''),
    );
  }

  @override
  Future<List<SavedMovie>> load(String uid) async {
    final db = await _open();
    final rows = await db.query(
      _table,
      where: 'user_id = ?',
      whereArgs: [uid],
      orderBy: 'rowid DESC',
    );
    return rows.map(SavedMovie.fromMap).toList();
  }

  @override
  Future<void> add(String uid, SavedMovie entry) async {
    final db = await _open();
    await db.insert(_table, {
      'user_id': uid,
      ...entry.toMap(),
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  @override
  Future<void> update(String uid, SavedMovie entry) async {
    final db = await _open();
    await db.update(
      _table,
      {'watched': entry.watched ? 1 : 0, 'rating': entry.rating},
      where: _item,
      whereArgs: [uid, entry.movie.id],
    );
  }

  @override
  Future<void> remove(String uid, int movieId) async {
    final db = await _open();
    await db.delete(_table, where: _item, whereArgs: [uid, movieId]);
  }
}
