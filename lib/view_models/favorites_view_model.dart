import 'package:flutter/foundation.dart';
import 'package:movielog/core/session/session_guard.dart';
import 'package:movielog/core/utils/map_bounded.dart';
import 'package:movielog/core/utils/safe_notify.dart';
import 'package:movielog/data/models/favorite_response_dto.dart';
import 'package:movielog/data/models/tmdb_movie_dto.dart';
import 'package:movielog/data/services/favorite_api_service.dart';
import 'package:movielog/data/services/tmdb_movie_service.dart';

import 'load_phase.dart';

typedef FavoriteListItem = ({
  FavoriteResponseDto favorite,
  TmdbMovieDto? movie,
});

class FavoritesViewModel extends ChangeNotifier with SafeNotify {
  FavoritesViewModel(this._favorites, this._tmdb, this._guard, this._email)
    : _sessionGeneration = _guard.generation;

  final FavoriteApiService _favorites;
  final TmdbMovieService _tmdb;
  final SessionGuard _guard;
  final String _email;
  final int _sessionGeneration;
  int _refreshGeneration = 0;
  LoadPhase phase = LoadPhase.idle;
  List<FavoriteListItem> items = const [];
  final _retrying = <int>{};

  bool isRetrying(int movieId) => _retrying.contains(movieId);

  Future<void> refresh() async {
    if (!_isCurrent(_refreshGeneration)) return;
    final generation = ++_refreshGeneration;
    _retrying.clear();
    phase = LoadPhase.loading;
    notifyIfAlive();
    try {
      final favorites = await _favorites.fetchMyFavorites();
      if (!_isCurrent(generation)) return;
      final updated = await mapBounded(favorites, 5, (favorite) async {
        final movie = _isCurrent(generation)
            ? await _loadMovie(favorite.movieId)
            : null;
        return (favorite: favorite, movie: movie);
      });
      if (!_isCurrent(generation)) return;
      items = List.unmodifiable(updated);
      phase = items.isEmpty ? LoadPhase.empty : LoadPhase.success;
    } catch (_) {
      if (_isCurrent(generation)) phase = LoadPhase.error;
    } finally {
      if (_isCurrent(generation)) notifyIfAlive();
    }
  }

  Future<void> retryMovie(int movieId) async {
    final generation = _refreshGeneration;
    if (!_isCurrent(generation) ||
        phase != LoadPhase.success ||
        !_retrying.add(movieId)) {
      return;
    }
    notifyIfAlive();
    try {
      final movie = await _loadMovie(movieId);
      if (!_isCurrent(generation) || movie == null) return;
      items = List.unmodifiable(
        items.map(
          (item) => item.favorite.movieId == movieId
              ? (favorite: item.favorite, movie: movie)
              : item,
        ),
      );
    } finally {
      if (_isCurrent(generation)) {
        _retrying.remove(movieId);
        notifyIfAlive();
      }
    }
  }

  Future<TmdbMovieDto?> _loadMovie(int movieId) async {
    try {
      final movie = await _tmdb.fetchMovieDetail(movieId);
      return movie.id == movieId ? movie : null;
    } catch (_) {
      return null;
    }
  }

  bool _isCurrent(int refreshGeneration) =>
      !isDisposed &&
      _refreshGeneration == refreshGeneration &&
      _guard.isCurrent(_sessionGeneration, _email);
}
