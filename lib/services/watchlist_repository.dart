import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/saved_movie.dart';

// Firestore accepted the field change but the updated row could not be read.
class SavedWithoutRefresh implements Exception {
  const SavedWithoutRefresh();
}

abstract interface class WatchlistRepository {
  Future<List<SavedMovie>> load(String uid);
  Future<SavedMovie> add(String uid, SavedMovie entry);
  Future<SavedMovie> updateWatched(String uid, int movieId, bool watched);
  Future<SavedMovie> updateRating(String uid, int movieId, int? rating);
  Future<SavedMovie?> remove(String uid, int movieId);
}

class FirestoreWatchlistRepository implements WatchlistRepository {
  FirestoreWatchlistRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;
  static const _server = GetOptions(source: Source.server);

  CollectionReference<Map<String, dynamic>> _watchlist(String uid) =>
      _firestore.collection('users').doc(uid).collection('watchlist');

  @override
  Future<List<SavedMovie>> load(String uid) async {
    final snapshot = await _watchlist(uid)
        .orderBy('saved_at', descending: true)
        .get(_server);
    return snapshot.docs.map(_decode).whereType<SavedMovie>().toList();
  }

  @override
  Future<SavedMovie> add(String uid, SavedMovie entry) async {
    final document = _watchlist(uid).doc(entry.movie.id.toString());
    final previous = await document.get(_server);
    if (previous.exists) return _decodeExisting(previous);

    try {
      await document.set({
        ...entry.toMap(),
        'saved_at': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      if (error.code != 'permission-denied') rethrow;
      // The rules preserve the first save if another device created it.
      final saved = await document.get(_server);
      if (!saved.exists) rethrow;
      return _decodeExisting(saved);
    }
    return entry;
  }

  @override
  Future<SavedMovie> updateWatched(String uid, int movieId, bool watched) =>
      _updateField(uid, movieId, 'watched', watched);

  @override
  Future<SavedMovie> updateRating(String uid, int movieId, int? rating) =>
      _updateField(uid, movieId, 'rating', rating);

  Future<SavedMovie> _updateField(
    String uid,
    int movieId,
    String field,
    Object? value,
  ) async {
    final document = _watchlist(uid).doc(movieId.toString());
    await document.update({field: value});
    try {
      return _decodeExisting(await document.get(_server));
    } on FirebaseException {
      throw const SavedWithoutRefresh();
    }
  }

  @override
  Future<SavedMovie?> remove(String uid, int movieId) async {
    final document = _watchlist(uid).doc(movieId.toString());
    final previous = await document.get(_server);
    if (!previous.exists) return null;

    final entry = _decodeExisting(previous);
    await document.delete();
    return entry;
  }

  SavedMovie? _decode(DocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    if (data == null) return null;
    final entry = SavedMovie.fromMap(data);
    return entry != null && entry.movie.id.toString() == document.id
        ? entry
        : null;
  }

  SavedMovie _decodeExisting(DocumentSnapshot<Map<String, dynamic>> document) {
    final entry = _decode(document);
    if (entry == null) throw StateError('Invalid saved movie.');
    return entry;
  }
}
