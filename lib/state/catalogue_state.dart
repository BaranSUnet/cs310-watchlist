import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/movie.dart';
import '../models/movie_filters.dart';
import '../services/movie_service.dart';

class CatalogueState extends ChangeNotifier {
  CatalogueState(this._service, String uid)
    : _filterPreference = 'discover_filters.$uid';

  final String _filterPreference;

  final MovieService _service;
  Future<void> _preferenceWrites = Future.value();
  MovieFilters _filters = const MovieFilters();
  List<Movie> _movies = const [];
  bool _loading = false;
  bool _restoredFilters = false;
  bool _disposed = false;
  int _requestId = 0;
  String? _error;
  String? _settingsWarning;

  MovieFilters get filters => _filters;
  List<Movie> get movies => _movies;
  bool get loading => _loading;
  String? get error => _error;
  String? get settingsWarning => _settingsWarning;

  Future<void> load() async {
    final request = _startRequest();
    if (!_restoredFilters) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final stored = prefs.getString(_filterPreference);
        if (!_isCurrent(request)) return;
        if (stored != null) {
          final json = jsonDecode(stored);
          if (json is Map<String, dynamic>) {
            _filters = MovieFilters.fromJson(json);
          }
        }
      } catch (_) {
        if (!_isCurrent(request)) return;
        _settingsWarning = 'Could not restore Discover filters.';
      }
      _restoredFilters = true;
    }
    await _fetch(request, _filters);
  }

  Future<void> apply(MovieFilters filters) async {
    _restoredFilters = true;
    _filters = filters;
    _settingsWarning = null;
    final request = _startRequest();
    // Queue writes so a slower save cannot put an earlier selection back.
    _preferenceWrites = _preferenceWrites.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final saved = await prefs.setString(
          _filterPreference,
          jsonEncode(filters.toJson()),
        );
        if (!saved) _reportUnsaved(request);
      } catch (_) {
        _reportUnsaved(request);
      }
    });
    await Future.wait([_preferenceWrites, _fetch(request, filters)]);
  }

  int _startRequest() {
    final request = ++_requestId;
    _loading = true;
    _error = null;
    notifyListeners();
    return request;
  }

  Future<void> _fetch(int request, MovieFilters filters) async {
    try {
      final movies = await _service.discover(filters);
      if (!_isCurrent(request)) return;
      _movies = List.unmodifiable(movies);
    } on MovieServiceException catch (error) {
      if (!_isCurrent(request)) return;
      _movies = const [];
      _error = error.message;
    } catch (_) {
      if (!_isCurrent(request)) return;
      _movies = const [];
      _error = 'Could not load movies. Try again.';
    } finally {
      if (_isCurrent(request)) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  void _reportUnsaved(int request) {
    if (!_isCurrent(request)) return;
    _settingsWarning = 'Could not save Discover filters.';
    notifyListeners();
  }

  bool _isCurrent(int request) => !_disposed && request == _requestId;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
