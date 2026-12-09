import 'package:flutter/foundation.dart';

import '../models/movie.dart';
import '../models/saved_movie.dart';
import '../services/watchlist_repository.dart';

class WatchlistState extends ChangeNotifier {
  WatchlistState(this._repository, this._uid);

  final WatchlistRepository _repository;
  final String _uid;
  List<SavedMovie> _entries = [];
  bool _disposed = false;
  bool loading = true;
  bool saving = false;
  String? error;

  List<SavedMovie> get entries => List.unmodifiable(_entries);
  bool get canWrite => !_disposed && !loading && !saving && error == null;
  bool contains(int movieId) =>
      _entries.any((entry) => entry.movie.id == movieId);

  Future<void> load() async {
    loading = true;
    error = null;
    _notify();
    try {
      _entries = await _repository.load(_uid);
    } catch (_) {
      error = 'Could not load your watchlist.';
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<bool> add(Movie movie) => _insert(SavedMovie(movie));

  Future<bool> restore(SavedMovie entry) => _insert(entry);

  Future<bool> _insert(SavedMovie entry) async {
    if (contains(entry.movie.id)) return true;
    return _write(() async {
      await _repository.add(_uid, entry);
      _entries.insert(0, entry);
    });
  }

  Future<bool> setWatched(SavedMovie entry, bool watched) =>
      _update(SavedMovie(entry.movie, watched: watched, rating: entry.rating));

  Future<bool> setRating(SavedMovie entry, int? rating) =>
      _update(SavedMovie(entry.movie, watched: entry.watched, rating: rating));

  Future<bool> _update(SavedMovie entry) => _write(() async {
    final index = _entries.indexWhere(
      (item) => item.movie.id == entry.movie.id,
    );
    if (index == -1) return;
    await _repository.update(_uid, entry);
    _entries[index] = entry;
  });

  Future<bool> remove(int movieId) => _write(() async {
    await _repository.remove(_uid, movieId);
    _entries.removeWhere((entry) => entry.movie.id == movieId);
  });

  Future<SavedMovie?> removeForUndo(int movieId) async {
    final entry = _entries
        .where((item) => item.movie.id == movieId)
        .firstOrNull;
    if (entry == null || !await remove(movieId)) return null;
    return entry;
  }

  Future<bool> _write(Future<void> Function() action) async {
    if (!canWrite) return false;
    saving = true;
    _notify();
    try {
      await action();
      return true;
    } catch (_) {
      return false;
    } finally {
      saving = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
