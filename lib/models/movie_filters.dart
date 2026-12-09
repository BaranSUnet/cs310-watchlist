import 'movie.dart';

class MovieFilters {
  const MovieFilters({this.genre = 'All genres', this.year, this.score = 0});

  factory MovieFilters.fromJson(Map<String, dynamic> json) {
    final genre = json['genre'];
    final year = json['year'];
    final score = json['score'];
    return MovieFilters(
      genre: genre is String && movieGenreIds.containsKey(genre)
          ? genre
          : 'All genres',
      year: year is int && year >= 1888 && year <= 2100 ? year : null,
      score: score is num && score.isFinite ? score.clamp(0, 10).toDouble() : 0,
    );
  }

  final String genre;
  final int? year;
  final double score;

  int? get genreId => movieGenreIds[genre];

  bool matches(Movie movie) =>
      (genreId == null || movie.genre == genre) &&
      (year == null || movie.year >= year!) &&
      movie.score >= score;

  String get summary {
    final yearLabel = year == null ? 'Any year' : '$year+';
    final scoreLabel = score == 0
        ? 'Any score'
        : '${score.toStringAsFixed(1)}+ TMDB';
    return '$genre  ·  $yearLabel  ·  $scoreLabel';
  }

  Map<String, dynamic> toJson() => {
    'genre': genre,
    'year': year,
    'score': score,
  };
}
