import 'package:flutter/foundation.dart';

import '../models/movie.dart';
import '../models/saved_movie.dart';
import '../services/watchlist_repository.dart';

enum _WatchlistPhase { initial, loading, ready, saving, failed, disposed }

class WatchlistState extends ChangeNotifier {
  WatchlistState(this._repository, this._uid);

  final WatchlistRepository _repository;
  final String _uid;
  final List<SavedMovie> _entries = [];
  _WatchlistPhase _phase = _WatchlistPhase.initial;

  List<SavedMovie> get entries => List.unmodifiable(_entries);
  bool get loading =>
      _phase == _WatchlistPhase.initial || _phase == _WatchlistPhase.loading;
  bool get saving => _phase == _WatchlistPhase.saving;
  bool get canWrite => _phase == _WatchlistPhase.ready;
  String? get error => _phase == _WatchlistPhase.failed
      ? 'Could not load your watchlist.'
      : null;

  bool contains(int movieId) => _indexOf(movieId) != -1;

  int _indexOf(int movieId) =>
      _entries.indexWhere((entry) => entry.movie.id == movieId);

  Future<void> load() async {
    if (_phase == _WatchlistPhase.loading ||
        saving ||
        _phase == _WatchlistPhase.disposed) {
      return;
    }

    _changePhase(_WatchlistPhase.loading);
    try {
      final loaded = await _repository.load(_uid);
      if (_phase == _WatchlistPhase.disposed) return;
      _entries
        ..clear()
        ..addAll(loaded);
      _changePhase(_WatchlistPhase.ready);
    } catch (_) {
      _changePhase(_WatchlistPhase.failed);
    }
  }

  Future<bool> add(Movie movie) => restore(SavedMovie(movie));

  Future<bool> restore(SavedMovie entry) async {
    if (_phase == _WatchlistPhase.disposed) return false;
    if (contains(entry.movie.id)) return true;
    return _write(
      () => _repository.add(_uid, entry),
      (stored) => _entries.insert(0, stored),
    );
  }

  Future<bool> setWatched(SavedMovie entry, bool watched) {
    final movieId = entry.movie.id;
    return _update(
      movieId,
      () => _repository.updateWatched(_uid, movieId, watched),
    );
  }

  Future<bool> setRating(SavedMovie entry, int? rating) {
    final movieId = entry.movie.id;
    return _update(
      movieId,
      () => _repository.updateRating(_uid, movieId, rating),
    );
  }

  Future<bool> _update(int movieId, Future<SavedMovie> Function() request) {
    final index = _indexOf(movieId);
    if (index == -1) return Future.value(false);
    return _write(request, (stored) => _entries[index] = stored);
  }

  Future<bool> remove(int movieId) => _delete(movieId);

  Future<SavedMovie?> removeForUndo(int movieId) async {
    SavedMovie? removed;
    await _delete(movieId, onRemoved: (stored) => removed = stored);
    return removed;
  }

  Future<bool> _delete(int movieId, {ValueChanged<SavedMovie?>? onRemoved}) {
    return _write(() => _repository.remove(_uid, movieId), (stored) {
      _entries.removeWhere((entry) => entry.movie.id == movieId);
      onRemoved?.call(stored);
    });
  }

  Future<bool> _write<T>(
    Future<T> Function() request,
    void Function(T) apply,
  ) async {
    if (!canWrite) return false;
    _changePhase(_WatchlistPhase.saving);
    try {
      final stored = await request();
      // A request from an old session can finish after its Provider is disposed.
      if (_phase == _WatchlistPhase.disposed) return false;
      apply(stored);
      return true;
    } catch (_) {
      return false;
    } finally {
      _changePhase(_WatchlistPhase.ready);
    }
  }

  void _changePhase(_WatchlistPhase phase) {
    if (_phase == _WatchlistPhase.disposed) return;
    _phase = phase;
    notifyListeners();
  }

  @override
  void dispose() {
    _phase = _WatchlistPhase.disposed;
    super.dispose();
  }
}
