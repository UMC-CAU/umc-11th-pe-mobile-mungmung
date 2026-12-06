import 'package:flutter/foundation.dart';
import 'package:movielog/core/utils/safe_notify.dart';
import 'package:movielog/data/models/tmdb_genre_dto.dart';
import 'package:movielog/data/models/tmdb_movie_dto.dart';
import 'package:movielog/data/services/tmdb_movie_service.dart';

import 'load_phase.dart';

class PagedMoviesViewModel extends ChangeNotifier with SafeNotify {
  PagedMoviesViewModel(this._api, {this.searchMode = false});

  final TmdbMovieService _api;
  final bool searchMode;
  List<TmdbMovieDto> movies = const [];
  List<TmdbGenreDto> genres = const [];
  LoadPhase phase = LoadPhase.idle;
  List<int>? _genreIds;
  List<int>? get selectedGenreIds => _genreIds;
  String query = '';
  int nextPage = 1;
  int totalPages = 0;
  bool isLoadingMore = false;
  bool loadMoreError = false;
  bool _loadingGenres = false;
  int _generation = 0;

  bool get hasMore => phase == LoadPhase.success && nextPage <= totalPages;

  Future<void> loadGenres() async {
    if (isDisposed || _loadingGenres || genres.isNotEmpty) return;
    _loadingGenres = true;
    try {
      final result = await _api.fetchGenres();
      if (!isDisposed) genres = result;
    } catch (_) {
      // The full movie list and search remain available if genres fail.
    } finally {
      _loadingGenres = false;
      notifyIfAlive();
    }
  }

  Future<void> loadInitial({List<int>? genreIds, String query = ''}) async {
    if (isDisposed) return;
    final ids = genreIds?.where((id) => id > 0).toSet().toList() ?? [];
    ids.sort();
    _genreIds = ids.isEmpty ? null : List.unmodifiable(ids);
    this.query = query.trim();
    final generation = ++_generation;
    movies = const [];
    nextPage = 1;
    totalPages = 0;
    isLoadingMore = false;
    loadMoreError = false;
    phase = searchMode && this.query.isEmpty
        ? LoadPhase.idle
        : LoadPhase.loading;
    notifyIfAlive();
    if (phase == LoadPhase.loading) {
      await _loadPage(generation, 1);
    }
  }

  Future<void> reload() => loadInitial(genreIds: _genreIds, query: query);

  Future<void> loadNextPage() async {
    if (isDisposed || !hasMore || isLoadingMore) return;
    final generation = _generation;
    final requestedPage = nextPage;
    isLoadingMore = true;
    loadMoreError = false;
    notifyIfAlive();
    await _loadPage(generation, requestedPage);
  }

  Future<void> _loadPage(int generation, int requestedPage) async {
    final first = requestedPage == 1;
    try {
      final result = searchMode
          ? await _api.searchMovies(page: requestedPage, query: query)
          : await _api.discoverMovies(page: requestedPage, genreIds: _genreIds);
      if (!_isCurrent(generation)) return;
      if (result.page != requestedPage) {
        throw const FormatException('요청한 페이지와 응답 페이지가 다릅니다.');
      }
      final byId = {for (final movie in movies) movie.id: movie};
      for (final movie in result.results) {
        byId.putIfAbsent(movie.id, () => movie);
      }
      movies = List.unmodifiable(byId.values);
      totalPages = result.totalPages.clamp(0, 500);
      nextPage = requestedPage + 1;
      phase = movies.isEmpty ? LoadPhase.empty : LoadPhase.success;
    } catch (_) {
      if (!_isCurrent(generation)) return;
      if (first) {
        phase = LoadPhase.error;
      } else {
        loadMoreError = true;
      }
    } finally {
      if (_isCurrent(generation)) {
        isLoadingMore = false;
        notifyIfAlive();
      }
    }
  }

  bool _isCurrent(int generation) => !isDisposed && generation == _generation;
}
