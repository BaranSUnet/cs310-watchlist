import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/movie.dart';
import '../models/movie_filters.dart';

abstract interface class MovieService {
  Future<List<Movie>> discover(MovieFilters filters);
  Future<List<Movie>> search(String query, {int? year});
  Future<Movie> details(int movieId);
}

class MovieServiceException implements Exception {
  const MovieServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class TmdbMovieService implements MovieService {
  TmdbMovieService({
    required this.client,
    String token = const String.fromEnvironment('TMDB_READ_TOKEN'),
  }) : _token = token.trim();

  final http.Client client;
  final String _token;

  @override
  Future<List<Movie>> discover(MovieFilters filters) {
    final genreId = filters.genreId;
    final year = filters.year;
    return _list('/3/discover/movie', {
      'include_adult': 'false',
      'sort_by': 'popularity.desc',
      if (genreId != null) 'with_genres': '$genreId',
      if (year != null) 'primary_release_date.gte': '$year-01-01',
      if (filters.score > 0) 'vote_average.gte': '${filters.score}',
    }, preferredGenre: filters.genre);
  }

  @override
  Future<List<Movie>> search(String query, {int? year}) {
    final title = query.trim();
    if (title.isEmpty) return Future.value(const []);
    return _list('/3/search/movie', {
      'query': title,
      'include_adult': 'false',
      if (year != null) 'primary_release_year': '$year',
    });
  }

  @override
  Future<Movie> details(int movieId) async {
    final data = await _get('/3/movie/$movieId');
    final movie = Movie.fromJson(data);
    if (movie.id != movieId || movie.id <= 0) {
      throw const MovieServiceException('This movie could not be loaded.');
    }
    return movie;
  }

  Future<List<Movie>> _list(
    String path,
    Map<String, String> query, {
    String? preferredGenre,
  }) async {
    final json = await _get(path, query);
    final results = json['results'];
    if (results is! List) {
      throw const MovieServiceException(
        'TMDB returned an unexpected response.',
      );
    }
    final movies = results
        .whereType<Map<String, dynamic>>()
        .map((row) => Movie.fromJson(row, preferredGenre: preferredGenre))
        .where((movie) => movie.id > 0)
        .toList();
    if (results.isNotEmpty && movies.isEmpty) {
      throw const MovieServiceException(
        'TMDB returned an unexpected response.',
      );
    }
    return movies;
  }

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, String>? query,
  ]) async {
    if (_token.isEmpty) {
      throw const MovieServiceException('The TMDB read token is missing.');
    }

    try {
      final uri = Uri.https('api.themoviedb.org', path, query);
      final response = await client
          .get(
            uri,
            headers: {
              'Authorization': 'Bearer $_token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 10));

      switch (response.statusCode) {
        case 200:
          final json = jsonDecode(utf8.decode(response.bodyBytes));
          if (json is Map<String, dynamic>) return json;
          throw const FormatException();
        case 401:
        case 403:
          throw const MovieServiceException(
            'The TMDB read token was rejected.',
          );
        case 404:
          throw const MovieServiceException(
            'This movie is no longer available.',
          );
        case 429:
          throw const MovieServiceException(
            'Too many requests. Try again shortly.',
          );
        default:
          throw const MovieServiceException(
            'TMDB could not load movies. Try again.',
          );
      }
    } on TimeoutException {
      throw const MovieServiceException('The request timed out. Try again.');
    } on http.ClientException {
      throw const MovieServiceException(
        'Could not connect to TMDB. Check your connection.',
      );
    } on FormatException {
      throw const MovieServiceException(
        'TMDB returned an unexpected response.',
      );
    }
  }
}
