import 'movie.dart';

class SavedMovie {
  const SavedMovie(this.movie, {this.watched = false, this.rating});

  static SavedMovie? fromMap(Map<String, Object?> row) {
    final movie = Movie.fromJson({
      'id': row['movie_id'],
      'title': row['title'],
      'genre': row['genre'],
      'year': row['release_year'],
      'score': row['score'],
      'overview': row['overview'],
      'poster_path': row['poster_path'],
    });
    if (movie.id <= 0) return null;

    final rating = row['rating'];
    return SavedMovie(
      movie,
      watched: row['watched'] == true || row['watched'] == 1,
      rating: rating is int && rating >= 1 && rating <= 5 ? rating : null,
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
    'watched': watched,
    'rating': rating,
  };
}
