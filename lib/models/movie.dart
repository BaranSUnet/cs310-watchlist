const movieGenreIds = <String, int>{
  'Action': 28,
  'Adventure': 12,
  'Animation': 16,
  'Comedy': 35,
  'Crime': 80,
  'Documentary': 99,
  'Drama': 18,
  'Family': 10751,
  'Fantasy': 14,
  'History': 36,
  'Horror': 27,
  'Music': 10402,
  'Mystery': 9648,
  'Romance': 10749,
  'Sci-Fi': 878,
  'TV Movie': 10770,
  'Thriller': 53,
  'War': 10752,
  'Western': 37,
};

class Movie {
  const Movie(
    this.id,
    this.title,
    this.genre,
    this.year,
    this.score,
    this.overview,
    this.posterPath,
  );

  factory Movie.fromJson(Map<String, dynamic> json, {String? preferredGenre}) {
    final releaseDate = _text(json['release_date']);
    final releaseYear = releaseDate.length >= 4
        ? int.tryParse(releaseDate.substring(0, 4))
        : null;
    final score = _number(json['vote_average'] ?? json['score']) ?? 0;
    final title = _text(json['title']);
    return Movie(
      _integer(json['id']) ?? 0,
      title.isEmpty ? 'Untitled movie' : title,
      _genre(json, preferredGenre),
      _integer(json['year']) ?? releaseYear ?? 0,
      score.clamp(0, 10).toDouble(),
      _text(json['overview']),
      _text(json['poster_path'] ?? json['posterPath']),
    );
  }

  final int id;
  final String title;
  final String genre;
  final int year;
  final double score;
  final String overview;
  final String posterPath;

  String get posterUrl {
    if (posterPath.isEmpty) return '';
    final path = posterPath.startsWith('/') ? posterPath : '/$posterPath';
    return 'https://image.tmdb.org/t/p/w500$path';
  }

  String get scoreText => score.toStringAsFixed(1);

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'genre': genre,
    'year': year,
    'score': score,
    'overview': overview,
    'posterPath': posterPath,
  };

  static String _genre(Map<String, dynamic> json, String? preferredGenre) {
    final stored = _text(json['genre']);
    if (stored.isNotEmpty) return stored;

    final fullGenres = json['genres'];
    if (fullGenres is List) {
      for (final genre in fullGenres) {
        if (genre is Map) {
          final name = _text(genre['name']);
          if (name.isNotEmpty) {
            return name == 'Science Fiction' ? 'Sci-Fi' : name;
          }
        }
      }
    }

    final ids = json['genre_ids'];
    if (ids is List) {
      // A filter can match the second or third genre in the response.
      if (preferredGenre != null &&
          movieGenreIds.containsKey(preferredGenre) &&
          ids.contains(movieGenreIds[preferredGenre])) {
        return preferredGenre;
      }
      for (final id in ids) {
        for (final entry in movieGenreIds.entries) {
          if (entry.value == id) return entry.key;
        }
      }
    }
    return 'Genre unavailable';
  }
}

String _text(Object? value) => value is String ? value.trim() : '';

int? _integer(Object? value) {
  if (value is int) return value;
  return value is String ? int.tryParse(value) : null;
}

double? _number(Object? value) {
  final number = value is num
      ? value.toDouble()
      : double.tryParse(_text(value));
  return number != null && number.isFinite ? number : null;
}
