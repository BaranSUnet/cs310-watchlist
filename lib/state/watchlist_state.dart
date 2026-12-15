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
  bool _loadInProgress = false;
  bool loading = true;
  bool saving = false;
  String? error;

  List<SavedMovie> get entries => List.unmodifiable(_entries);
  bool get canWrite => !_disposed && !loading && !saving && error == null;
  bool contains(int movieId) =>
      _entries.any((entry) => entry.movie.id == movieId);

  Future<void> load() async {
    if (_disposed || _loadInProgress || saving) return;
    _loadInProgress = true;
    loading = true;
    error = null;
    _notify();
    try {
      _entries = await _repository.load(_uid);
    } catch (_) {
      error = 'Could not load your watchlist.';
    } finally {
      loading = false;
      _loadInProgress = false;
      _notify();
    }
  }

  Future<bool> add(Movie movie) => _insert(SavedMovie(movie));

  Future<bool> restore(SavedMovie entry) => _insert(entry);

  Future<bool> _insert(SavedMovie entry) async {
    if (_disposed) return false;
    if (contains(entry.movie.id)) return true;
    return _write(() async {
      final stored = await _repository.add(_uid, entry);
      _entries.insert(0, stored);
    });
  }

  Future<bool> setWatched(SavedMovie entry, bool watched) => _update(
    entry.movie.id,
    (movieId) => _repository.updateWatched(_uid, movieId, watched),
  );

  Future<bool> setRating(SavedMovie entry, int? rating) => _update(
    entry.movie.id,
    (movieId) => _repository.updateRating(_uid, movieId, rating),
  );

  Future<bool> _update(int movieId, Future<SavedMovie> Function(int) update) {
    final index = _entries.indexWhere((item) => item.movie.id == movieId);
    if (index == -1) return Future.value(false);
    return _write(() async {
      _entries[index] = await update(movieId);
    });
  }

  Future<bool> remove(int movieId) => _write(() async {
    await _remove(movieId);
  });

  Future<SavedMovie?> removeForUndo(int movieId) async {
    SavedMovie? deleted;
    final removed = await _write(() async {
      deleted = await _remove(movieId);
    });
    return removed ? deleted : null;
  }

  Future<SavedMovie?> _remove(int movieId) async {
    final deleted = await _repository.remove(_uid, movieId);
    _entries.removeWhere((entry) => entry.movie.id == movieId);
    return deleted;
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
