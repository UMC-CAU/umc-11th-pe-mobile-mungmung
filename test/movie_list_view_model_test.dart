import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movielog/data/models/tmdb_genre_dto.dart';
import 'package:movielog/data/models/tmdb_movie_dto.dart';
import 'package:movielog/data/models/tmdb_movie_page.dart';
import 'package:movielog/data/services/tmdb_movie_service.dart';
import 'package:movielog/view_models/load_phase.dart';
import 'package:movielog/view_models/paged_movies_view_model.dart';

TmdbMovieDto listMovie(int id) => TmdbMovieDto(
  id: id,
  title: 'Movie $id',
  overview: '',
  posterPath: null,
  backdropPath: null,
  releaseDate: null,
  genreIds: [18],
  voteAverage: 8,
  popularity: 1,
);
TmdbMoviePageDto listPage(List<int> ids, {int page = 1, int totalPages = 1}) =>
    TmdbMoviePageDto(
      page: page,
      results: ids.map(listMovie).toList(),
      totalPages: totalPages,
      totalResults: ids.length,
    );

class ListMovieService extends TmdbMovieService {
  ListMovieService() : super(Dio());
  int genreCalls = 0;
  final requests = <({int page, List<int>? genres})>[];
  Future<TmdbMoviePageDto> Function(int, List<int>?)? respond;

  @override
  Future<List<TmdbGenreDto>> fetchGenres() async {
    genreCalls++;
    return const [
      TmdbGenreDto(id: 18, name: '드라마'),
      TmdbGenreDto(id: 878, name: 'SF'),
    ];
  }

  @override
  Future<TmdbMoviePageDto> discoverMovies({
    required int page,
    List<int>? genreIds,
  }) async {
    requests.add((page: page, genres: genreIds?.toList()));
    return respond == null ? listPage([1, 2]) : respond!(page, genreIds);
  }
}

void main() {
  test(
    'requests the first page only, deduplicates and goes past 30 movies',
    () async {
      final service = ListMovieService()
        ..respond = (page, _) async => listPage(
          List.generate(20, (i) => (page - 1) * 19 + i + 1),
          page: page,
          totalPages: 2,
        );
      final vm = PagedMoviesViewModel(service);
      addTearDown(vm.dispose);
      await vm.loadGenres();
      await vm.loadInitial();
      expect(service.requests.map((r) => r.page), [1]);
      expect(vm.movies.length, 20);
      await vm.loadNextPage();
      expect(vm.movies.map((m) => m.id), List.generate(39, (i) => i + 1));
      expect(vm.hasMore, isFalse);
    },
  );

  test('a failed page keeps earlier cards and retries the same page', () async {
    final service = ListMovieService()
      ..respond = (page, _) async {
        if (page == 2) throw DioException(requestOptions: RequestOptions());
        return listPage([1], totalPages: 2);
      };
    final vm = PagedMoviesViewModel(service);
    addTearDown(vm.dispose);
    await vm.loadInitial();
    await vm.loadNextPage();
    expect(vm.loadMoreError, isTrue);
    expect(vm.movies.single.id, 1);
    expect(vm.nextPage, 2);
    service.respond = (page, _) async =>
        listPage([2], page: page, totalPages: 2);
    await vm.loadNextPage();
    expect(service.requests.map((r) => r.page), [1, 2, 2]);
    expect(vm.movies.map((m) => m.id), [1, 2]);
    expect(vm.loadMoreError, isFalse);
  });

  test(
    'new genres clear loading and ignore an older response and finally',
    () async {
      final slowPage = Completer<TmdbMoviePageDto>();
      final slowInitial = Completer<TmdbMoviePageDto>();
      final service = ListMovieService()
        ..respond = (page, ids) async {
          if (page == 2) return slowPage.future;
          if (ids?.contains(28) == true) return slowInitial.future;
          return listPage(ids ?? [1], totalPages: 2);
        };
      final vm = PagedMoviesViewModel(service);
      addTearDown(vm.dispose);
      await vm.loadInitial(genreIds: [18]);
      final oldMore = vm.loadNextPage();
      final oldInitial = vm.loadInitial(genreIds: [28]);
      expect(vm.movies, isEmpty);
      expect(vm.isLoadingMore, isFalse);
      await vm.loadInitial(genreIds: [878, 18, 878]);
      expect(service.requests.last.genres, [18, 878]);
      slowPage.complete(listPage([999], page: 2, totalPages: 2));
      slowInitial.completeError(StateError('old failure'));
      await Future.wait([oldMore, oldInitial]);
      expect(vm.movies.map((movie) => movie.id), [18, 878]);
      expect(vm.phase, LoadPhase.success);
      expect(vm.loadMoreError, isFalse);
      expect(vm.nextPage, 2);
    },
  );

  test('empty and disposed requests never publish extra data', () async {
    final service = ListMovieService()..respond = (_, _) async => listPage([]);
    final vm = PagedMoviesViewModel(service);
    await vm.loadInitial();
    expect(vm.phase, LoadPhase.empty);
    expect(vm.hasMore, isFalse);
    final pending = Completer<TmdbMoviePageDto>();
    service.respond = (_, _) => pending.future;
    final load = vm.reload();
    vm.dispose();
    pending.complete(listPage([3]));
    await load;
    expect(vm.movies, isEmpty);
  });
}
