import 'movie.dart';

class SavedMovie {
  const SavedMovie(this.movie, {this.watched = false, this.rating});

  factory SavedMovie.fromMap(Map<String, Object?> row) {
    final rating = row['rating'] as int?;
    return SavedMovie(
      Movie(
        row['movie_id'] as int,
        row['title'] as String? ?? 'Untitled',
        row['genre'] as String? ?? 'Unknown genre',
        row['release_year'] as int? ?? 0,
        (row['score'] as num?)?.toDouble() ?? 0,
        row['overview'] as String? ?? '',
        row['poster_path'] as String? ?? '',
      ),
      watched: row['watched'] == 1,
      rating: rating != null && rating >= 1 && rating <= 5 ? rating : null,
    );
  }

  final Movie movie;
  final bool watched;
  final int? rating;

  Map<String, Object?> toMap() => {
    'movie_id': movie.id,
    'title': movie.title,
    'genre': movie.genre,
    'release_year': movie.year,
    'score': movie.score,
    'overview': movie.overview,
    'poster_path': movie.posterPath,
    'watched': watched ? 1 : 0,
    'rating': rating,
  };
}
