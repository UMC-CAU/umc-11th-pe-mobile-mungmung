import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:movielog/core/network/auth_interceptor.dart';
import 'package:movielog/core/network/tmdb_client.dart';
import 'package:movielog/core/session/auth_session_bridge.dart';
import 'package:movielog/data/services/auth_api_service.dart';
import 'package:movielog/data/services/favorite_api_service.dart';
import 'package:movielog/data/services/member_api_service.dart';
import 'package:movielog/data/services/movie_record_api_service.dart';
import 'package:movielog/data/services/rating_api_service.dart';
import 'package:movielog/data/services/tmdb_movie_service.dart';
import 'package:movielog/router/app_router.dart';
import 'package:movielog/screens/movie_list_screen.dart';
import 'package:movielog/theme/app_theme.dart';
import 'package:movielog/view_models/auth_view_model.dart';
import 'package:movielog/view_models/paged_movies_view_model.dart';
import 'package:movielog/view_models/session_ratings.dart';
import 'package:provider/provider.dart';

import 'fake_token_storage.dart';

const firstAccount = 'account-a@example.test';
const secondAccount = 'account-b@example.test';
const _poster = 'https://image.tmdb.org/t/p/w500';
final _evidenceDirectory = Platform.environment['UMC9_EVIDENCE'];

Map<String, Object?> _movie(int id) => {
  'id': id,
  'title': switch (id) {
    101 => '별빛 아래 우리',
    102 => '달빛 산책',
    201 => '숲의 속삭임',
    301 => '새로운 궤도',
    _ => '영화 $id',
  },
  'overview': '낯선 도시에서 다시 만난 두 사람이 서로의 일상을 알아가는 이야기.',
  'release_date': '2026-03-18',
  'vote_average': 8.4,
  'genre_ids': [18],
  if (id == 101 || id == 102) 'poster_path': '/movie-$id.jpg',
  if (id == 101) 'backdrop_path': '/backdrop-101.jpg',
};

Map<String, Object?> _favorite(int id) => {
  'favoriteId': id + 2000,
  'movieId': id,
  'createdAt': '2026-11-23T00:00:00Z',
};

Map<String, Object?> _page(int page, List<int> movies, {int total = 1}) => {
  'page': page,
  'results': movies.map(_movie).toList(),
  'total_pages': total,
  'total_results': movies.length,
};

void _respond(
  RequestOptions request,
  RequestInterceptorHandler handler,
  Object? data, {
  int status = 200,
}) {
  final response = Response<dynamic>(
    requestOptions: request,
    data: data,
    statusCode: status,
  );
  if (status < 400) {
    handler.resolve(response);
  } else {
    handler.reject(
      DioException.badResponse(
        statusCode: status,
        requestOptions: request,
        response: response,
      ),
      true,
    );
  }
}

void _success(
  RequestOptions request,
  RequestInterceptorHandler handler,
  Object? result, {
  int status = 200,
}) => _respond(request, handler, {
  'isSuccess': true,
  'code': 'COMMON$status',
  'message': 'ok',
  'result': result,
}, status: status);

void _error(
  RequestOptions request,
  RequestInterceptorHandler handler,
  int status,
  String code,
) => _respond(request, handler, {
  'isSuccess': false,
  'code': code,
  'message': '테스트 오류',
  'result': null,
}, status: status);

class _Doubles {
  _Doubles() {
    auth = AuthViewModel(
      storage,
      AuthApiService(public),
      MemberApiService(protected),
    );
    bridge = AuthSessionBridge(auth);
    router = AppRouter.create(auth);
    protected.interceptors.add(
      AuthInterceptor(
        storage,
        origin: Uri.parse(protected.options.baseUrl),
        sessionVersion: () => auth.sessionVersion,
        canAuthorize: () => auth.mayAuthorize,
        onExpired: auth.expireSession,
      ),
    );
    protected.interceptors.add(InterceptorsWrapper(onRequest: _movieLog));
    public.interceptors.add(InterceptorsWrapper(onRequest: _movieLog));
    tmdb.interceptors.add(InterceptorsWrapper(onRequest: _tmdb));
  }

  final storage = FakeTokenStorage('fixture-session-a');
  final public = Dio(BaseOptions(baseUrl: 'https://workbook.devnoco.com'));
  final protected = Dio(BaseOptions(baseUrl: 'https://workbook.devnoco.com'));
  final tmdb = Dio(BaseOptions(baseUrl: 'https://api.themoviedb.org/3'));
  late final AuthViewModel auth;
  late final AuthSessionBridge bridge;
  late final GoRouter router;
  final favorites = <String, Set<int>>{
    'Bearer fixture-session-a': <int>{},
    'Bearer fixture-session-b': <int>{},
  };
  final requests = <({String method, String path, int? page, Object? data})>[];
  final favoriteA = 'Bearer fixture-session-a';
  final favoriteB = 'Bearer fixture-session-b';
  Set<int> get firstFavorites => favorites[favoriteA]!;
  final missingMovies = <int>{};
  String? nextFavoriteError;
  bool failFavoriteStatus = false;
  String? recordError;
  bool failFavorites = false;
  bool failPageTwo = false;
  int ratingId = 10;
  Duration favoriteDelay = Duration.zero;
  Duration favoriteWriteDelay = Duration.zero;
  Duration nextPageDelay = Duration.zero;

  void _movieLog(RequestOptions req, RequestInterceptorHandler handler) async {
    final path = req.uri.path;
    requests.add((method: req.method, path: path, page: null, data: req.data));
    final token = req.headers['Authorization'];
    final set = favorites[token];
    final id = int.tryParse(path.split('/').last);
    if (path == '/auth/login') {
      _success(req, handler, {
        'accessToken': 'fixture-session-b',
        'nickname': '두 번째 계정',
      });
      return;
    }
    if (path == '/members/me') {
      _success(req, handler, {
        'email': token == favoriteA ? firstAccount : secondAccount,
        'nickname': token == favoriteA ? '무비러버' : '두 번째 계정',
        'createdAt': '2026-11-23T00:00:00Z',
      });
      return;
    }
    if (path.startsWith('/favorites') && set != null) {
      if (req.method == 'GET' && id == null) {
        if (favoriteDelay > Duration.zero) {
          await Future<void>.delayed(favoriteDelay);
        }
        if (failFavorites) {
          _error(req, handler, 503, 'COMMON503');
        } else {
          _success(req, handler, set.map(_favorite).toList());
        }
      } else if (req.method == 'GET') {
        if (failFavoriteStatus) {
          _error(req, handler, 503, 'COMMON503');
        } else {
          _success(req, handler, {'isFavorite': set.contains(id)});
        }
      } else {
        final error = nextFavoriteError;
        nextFavoriteError = null;
        if (favoriteWriteDelay > Duration.zero) {
          await Future<void>.delayed(favoriteWriteDelay);
        }
        if (error == 'TIMEOUT_AFTER_COMMIT') {
          set.add(req.data['movieId'] as int);
          handler.reject(
            DioException.receiveTimeout(
              timeout: const Duration(seconds: 10),
              requestOptions: req,
            ),
          );
        } else if (error != null) {
          if (error == 'FAVORITE409_1') set.add(req.data['movieId'] as int);
          if (error == 'FAVORITE404_1') set.remove(id);
          _error(
            req,
            handler,
            int.parse(RegExp(r'\d{3}').firstMatch(error)!.group(0)!),
            error,
          );
        } else if (req.method == 'POST') {
          final movieId = req.data['movieId'] as int;
          set.add(movieId);
          _success(req, handler, _favorite(movieId), status: 201);
        } else if (req.method == 'DELETE') {
          set.remove(id);
          _success(req, handler, null);
        }
      }
      return;
    }
    if (req.method == 'POST' &&
        (path == '/movie-records' || path == '/ratings')) {
      if (recordError case final error?) {
        recordError = null;
        _error(req, handler, 400, error);
        return;
      }
      final movieId = req.data['movieId'] as int;
      final add = req.data['addToFavorites'] == true;
      if (add) set!.add(movieId);
      final rating = {
        'ratingId': ratingId++,
        'movieId': movieId,
        'score': req.data['score'],
        'comment': req.data['comment'],
        'createdAt': '2026-11-23T00:00:00Z',
      };
      final record = {
        'rating': rating,
        'favorite': add ? _favorite(movieId) : null,
      };
      _success(
        req,
        handler,
        path.endsWith('movie-records') ? record : rating,
        status: 201,
      );
      return;
    }
    _error(req, handler, 404, 'COMMON404');
  }

  void _tmdb(RequestOptions req, RequestInterceptorHandler handler) async {
    final page = req.queryParameters['page'] as int? ?? 1;
    final path = req.path;
    requests.add((
      method: req.method,
      path: path,
      page: page,
      data: req.queryParameters,
    ));
    if (path == '/genre/movie/list') {
      _respond(req, handler, {
        'genres': [
          {'id': 18, 'name': '드라마'},
          {'id': 10749, 'name': '로맨스'},
        ],
      });
    } else if (path == '/movie/popular') {
      _respond(req, handler, _page(page, [101, 102, 103, 104, 105, 106]));
    } else if (path == '/discover/movie') {
      final genre = req.queryParameters['with_genres'];
      if (genre == '18') {
        await Future<void>.delayed(const Duration(milliseconds: 650));
      }
      if (page == 2 && nextPageDelay > Duration.zero) {
        await Future<void>.delayed(nextPageDelay);
      }
      if (page == 2 && failPageTwo) {
        _error(req, handler, 503, 'TMDB503');
      } else {
        _respond(
          req,
          handler,
          _page(page, switch ((genre, page)) {
            ('18', _) => [201],
            (final String id, _) when id.contains('10749') => [301],
            (_, 1) => [101, 102, 103, 104, 105, 106, 107, 108],
            _ => [201, 301],
          }, total: genre == null ? 2 : 1),
        );
      }
    } else if (path == '/search/movie') {
      final query = req.queryParameters['query'];
      if (query == '느린 영화') {
        await Future<void>.delayed(const Duration(milliseconds: 650));
      }
      if (query == '오류') {
        _error(req, handler, 503, 'TMDB503');
      } else {
        final movies = switch (query) {
          '별빛' => page == 1 ? [101] : [201],
          '달빛' => [102],
          '느린 영화' => [201],
          _ => <int>[],
        };
        _respond(
          req,
          handler,
          _page(page, movies, total: query == '별빛' ? 2 : 1),
        );
      }
    } else {
      final id = int.parse(path.split('/').last);
      if (missingMovies.contains(id)) {
        _error(req, handler, 503, 'TMDB503');
      } else {
        _respond(req, handler, _movie(id));
      }
    }
  }

  Widget app() => MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: auth),
      Provider.value(value: bridge.guard),
      Provider.value(value: FavoriteApiService(protected)),
      Provider.value(value: MovieRecordApiService(protected)),
      Provider.value(value: RatingApiService(public, protected)),
      Provider.value(value: TmdbMovieService(tmdb)),
      ChangeNotifierProvider(
        create: (context) =>
            SessionRatings(context.read<RatingApiService>(), auth),
      ),
    ],
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
    ),
  );

  void dispose() {
    router.dispose();
    bridge.dispose();
    auth.dispose();
    public.close(force: true);
    protected.close(force: true);
    tmdb.close(force: true);
  }
}

Future<void> _capture(WidgetTester tester, String name) async {
  final dir = _evidenceDirectory;
  if (dir == null) return;
  await tester.runAsync(() async {
    final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    final image = await layer.toImage(Offset.zero & size, pixelRatio: 2);
    try {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('$dir/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(png!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

Future<void> _prepare(WidgetTester tester) async {
  tester.view.physicalSize = const Size(412, 890);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  if (_evidenceDirectory == null) return;
  await tester.runAsync(() async {
    for (final (url, file) in [
      ('movie-101', 'hero_under_the_starlight.jpg'),
      ('backdrop-101', 'hero_under_the_starlight.jpg'),
      ('movie-102', 'poster_echoes_of_the_void.jpg'),
    ]) {
      final bytes = await File('assets/images/posters/$file').readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      PaintingBinding.instance.imageCache.putIfAbsent(
        NetworkImage('$_poster/$url.jpg'),
        () => OneFrameImageStreamCompleter(
          Future.value(ImageInfo(image: frame.image)),
        ),
      );
    }
  });
}

Future<void> _mount(WidgetTester tester, _Doubles fixture) async {
  await _prepare(tester);
  await tester.runAsync(fixture.auth.restoreSession);
  await tester.pumpWidget(fixture.app());
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'register and remove by movieId; list refreshes after detail pop',
    (tester) async {
      final fx = _Doubles();
      addTearDown(fx.dispose);
      await _mount(tester, fx);
      fx.router.push('/movies/101');
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);
      await _capture(tester, '01-favorite-toggle/01-before');
      fx.favoriteWriteDelay = const Duration(milliseconds: 350);
      await tester.tap(find.byTooltip('즐겨찾기 등록'));
      await tester.pump();
      await _capture(tester, '01-favorite-toggle/02-saving');
      await tester.pump(const Duration(milliseconds: 400));
      fx.favoriteWriteDelay = Duration.zero;
      await tester.pumpAndSettle();
      expect(fx.firstFavorites, {101});
      expect(find.byTooltip('즐겨찾기 해제'), findsOneWidget);
      await _capture(tester, '01-favorite-toggle/03-added');
      await tester.tap(find.byTooltip('즐겨찾기 해제'));
      await tester.pumpAndSettle();
      expect(fx.firstFavorites, isEmpty);
      await _capture(tester, '01-favorite-toggle/04-removed');

      await tester.tap(find.byTooltip('즐겨찾기 등록'));
      await tester.pumpAndSettle();
      fx.router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('마이'));
      await tester.pumpAndSettle();
      await _capture(tester, '02-favorites-return/01-profile');
      await tester.tap(find.text('내 즐겨찾기'));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);
      await _capture(tester, '02-favorites-return/02-list');
      await tester.tap(find.text('별빛 아래 우리'));
      await tester.pumpAndSettle();
      expect(
        find.text('영화 상세'),
        findsOneWidget,
        reason: fx.router.routerDelegate.currentConfiguration.toString(),
      );
      await _capture(tester, '02-favorites-return/03-detail');
      await tester.tap(find.byTooltip('즐겨찾기 해제'));
      await tester.pumpAndSettle();
      await _capture(tester, '02-favorites-return/04-removed');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('아직 즐겨찾기한 영화가 없습니다.'), findsOneWidget);
      expect(
        fx.requests.where(
          (r) => r.path == '/favorites' && r.method == 'GET',
        ),
        hasLength(2),
      );
      await _capture(tester, '02-favorites-return/05-refreshed-empty');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('favorites list failure and retrying one TMDB row', (
    tester,
  ) async {
    final fx = _Doubles();
    addTearDown(fx.dispose);
    fx.firstFavorites.addAll([101, 102]);
    fx.failFavorites = true;
    fx.missingMovies.add(102);
    await _mount(tester, fx);
    fx.router.push('/my/favorites');
    await tester.pumpAndSettle();
    expect(find.text('즐겨찾기를 불러오지 못했습니다.'), findsOneWidget);
    await _capture(tester, '03-favorites-states/01-list-error');
    fx.failFavorites = false;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('별빛 아래 우리'), findsOneWidget);
    expect(find.text('영화 #102'), findsOneWidget);
    await _capture(tester, '03-favorites-states/02-partial-tmdb-error');
    fx.missingMovies.clear();
    await tester.tap(find.byTooltip('정보 다시 불러오기'));
    await tester.pumpAndSettle();
    expect(find.text('달빛 산책'), findsOneWidget);
    expect(fx.requests.where((r) => r.path == '/movie/101'), hasLength(1));
    await _capture(tester, '03-favorites-states/03-single-row-retried');
  });

  testWidgets(
    'manual next-page retry and automatic scroll use the same pager',
    (tester) async {
      final fx = _Doubles();
      addTearDown(fx.dispose);
      fx.failPageTwo = true;
      fx.nextPageDelay = const Duration(milliseconds: 350);
      await _prepare(tester);
      final vm = PagedMoviesViewModel(TmdbMovieService(fx.tmdb));
      addTearDown(vm.dispose);
      await tester.runAsync(() async {
        await vm.loadGenres();
        await vm.loadInitial();
      });
      Future<void> show({required bool automatic}) => tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: vm,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            home: MoviesScreen(key: ValueKey(automatic), automatic: automatic),
          ),
        ),
      );
      await show(automatic: false);
      await tester.pumpAndSettle();
      final list = find.byType(ListView);
      await tester.scrollUntilVisible(
        find.text('더 보기'),
        500,
        scrollable: find.descendant(
          of: list,
          matching: find.byType(Scrollable),
        ),
      );
      await _capture(tester, '04-paging-manual/01-more-button');
      await tester.tap(find.text('더 보기'));
      await tester.pump();
      await _capture(tester, '04-paging-manual/02-loading');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('다음 페이지 다시 시도'), findsOneWidget);
      await _capture(tester, '04-paging-manual/03-error');
      fx.failPageTwo = false;
      await tester.tap(find.text('다음 페이지 다시 시도'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(vm.movies.last.id, 301);
      await tester.scrollUntilVisible(
        find.text('모든 영화를 확인했습니다.'),
        270,
        scrollable: find.descendant(
          of: list,
          matching: find.byType(Scrollable),
        ),
      );
      await _capture(tester, '04-paging-manual/04-retry-success');
      expect(
        fx.requests
            .where((r) => r.path == '/discover/movie')
            .map((r) => r.page),
        [1, 2, 2],
      );

      await tester.runAsync(vm.reload);
      await show(automatic: true);
      await tester.pumpAndSettle();
      expect(find.text('더 보기'), findsNothing);
      await _capture(tester, '09-challenge-scroll/01-first-page');
      await tester.drag(list, const Offset(0, -630));
      await tester.pump();
      expect(vm.isLoadingMore, isTrue);
      await _capture(tester, '09-challenge-scroll/02-auto-loading');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(vm.movies.last.id, 301);
      await tester.scrollUntilVisible(
        find.text('모든 영화를 확인했습니다.'),
        270,
        scrollable: find.descendant(
          of: list,
          matching: find.byType(Scrollable),
        ),
      );
      await _capture(tester, '09-challenge-scroll/03-end');
    },
  );

  testWidgets(
    'search debounce, empty, error, late results and genre isolation',
    (tester) async {
      final fx = _Doubles();
      addTearDown(fx.dispose);
      await _mount(tester, fx);
      await tester.tap(find.text('영화'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('genre-18')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('genre-10749')));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('새로운 궤도'), findsOneWidget);
      expect(find.text('숲의 속삭임'), findsNothing);
      await _capture(tester, '06-late-responses/01-latest-genre');
      await tester.tap(find.byTooltip('영화 검색'));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);
      final field = find.byType(TextField);
      await tester.enterText(field, '별');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.enterText(field, '별빛');
      await tester.pump(const Duration(milliseconds: 499));
      expect(fx.requests.where((r) => r.path == '/search/movie'), isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('별빛 아래 우리'), findsOneWidget);
      expect(fx.requests.where((r) => r.path == '/search/movie'), hasLength(1));
      await _capture(tester, '05-search/01-debounced-result');
      await tester.tap(find.text('검색 결과 더 보기'));
      await tester.pumpAndSettle();
      expect(find.text('숲의 속삭임'), findsOneWidget);
      expect(
        fx.requests.where((r) => r.path == '/search/movie').map((r) => r.page),
        [1, 2],
      );
      await _capture(tester, '05-search/04-more-results');

      Future<void> submit(String q) async {
        await tester.enterText(field, q);
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
      }

      await submit('결과 없음 예시');
      expect(find.text('검색 결과가 없습니다.'), findsOneWidget);
      await _capture(tester, '05-search/02-empty');
      await submit('오류');
      expect(find.text('검색 결과를 불러오지 못했습니다.'), findsOneWidget);
      await _capture(tester, '05-search/03-error');
      await tester.enterText(field, '느린 영화');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      await submit('달빛');
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('달빛 산책'), findsOneWidget);
      expect(find.text('숲의 속삭임'), findsNothing);
      await _capture(tester, '06-late-responses/02-latest-query');
      await tester.tap(find.text('달빛 산책'));
      await tester.pumpAndSettle();
      expect(
        find.text('영화 상세'),
        findsOneWidget,
        reason: fx.router.routerDelegate.currentConfiguration.toString(),
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('달빛 산책'), findsOneWidget);
    },
  );

  testWidgets(
    'logout invalidates late favorites and isolates the next account',
    (tester) async {
      final fx = _Doubles();
      addTearDown(fx.dispose);
      fx.firstFavorites.add(101);
      fx.favorites[fx.favoriteB]!.add(102);
      await _mount(tester, fx);
      await tester.tap(find.text('마이'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('내 즐겨찾기'));
      await tester.pumpAndSettle();
      expect(find.text('별빛 아래 우리'), findsOneWidget);
      await _capture(tester, '07-session/01-account-a');
      await tester.pageBack();
      await tester.pumpAndSettle();
      fx.favoriteDelay = const Duration(seconds: 1);
      await tester.tap(find.text('내 즐겨찾기'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.runAsync(fx.auth.logout);
      await tester.pumpAndSettle();
      expect(find.text('MovieLog에 로그인'), findsOneWidget);
      await _capture(tester, '07-session/02-signed-out');
      await tester.runAsync(
        () => fx.auth.login(secondAccount, 'fixture-password'),
      );
      await tester.pumpAndSettle();
      fx.favoriteDelay = Duration.zero;
      fx.router.push('/my/favorites');
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('달빛 산책'), findsOneWidget);
      expect(find.text('별빛 아래 우리'), findsNothing);
      expect(tester.takeException(), isNull);
      await _capture(tester, '07-session/03-account-b');
    },
  );

  testWidgets('409 and 404 reconcile by GET; AUTH401 clears only once', (
    tester,
  ) async {
    final fx = _Doubles();
    addTearDown(fx.dispose);
    await _mount(tester, fx);
    fx.router.push('/movies/101');
    await tester.pumpAndSettle();
    final beforeWrite = fx.requests.length;
    fx.nextFavoriteError = 'FAVORITE409_1';
    await tester.tap(find.byTooltip('즐겨찾기 등록'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('즐겨찾기 해제'), findsOneWidget);
    await _capture(tester, '08-errors/01-409-reconciled');
    fx.nextFavoriteError = 'FAVORITE404_1';
    await tester.tap(find.byTooltip('즐겨찾기 해제'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('즐겨찾기 등록'), findsOneWidget);
    await _capture(tester, '08-errors/02-404-reconciled');
    expect(fx.requests.skip(beforeWrite).map((r) => r.method), [
      'POST',
      'GET',
      'DELETE',
      'GET',
    ]);
    fx.nextFavoriteError = 'COMMON403';
    await tester.tap(find.byTooltip('즐겨찾기 등록'));
    await tester.pumpAndSettle();
    expect(fx.auth.status, AuthStatus.signedIn);
    expect(fx.storage.clears, 0);
    expect(find.byTooltip('즐겨찾기 등록'), findsOneWidget);
    expect(find.text('즐겨찾기를 저장하지 못했습니다. 다시 시도해 주세요.'), findsOneWidget);
    await _capture(tester, '08-errors/03-403-previous-state');
    fx.nextFavoriteError = 'AUTH401_3';
    await tester.tap(find.byTooltip('즐겨찾기 등록'));
    await tester.pumpAndSettle();
    expect(fx.storage.clears, 1);
    expect(find.text('MovieLog에 로그인'), findsOneWidget);
    await _capture(tester, '08-errors/04-expired-session');
  });

  testWidgets(
    'a timed-out committed POST is reconciled by GET before any new write',
    (tester) async {
      final fx = _Doubles();
      addTearDown(fx.dispose);
      await _mount(tester, fx);
      fx.router.push('/movies/101');
      await tester.pumpAndSettle();
      final start = fx.requests.length;
      fx.nextFavoriteError = 'TIMEOUT_AFTER_COMMIT';
      fx.failFavoriteStatus = true;
      await tester.tap(find.byTooltip('즐겨찾기 등록'));
      await tester.pumpAndSettle();
      expect(fx.firstFavorites, {101});
      expect(find.byTooltip('즐겨찾기 등록'), findsOneWidget);
      expect(find.text('서버 상태를 확인하지 못했습니다. 다시 확인해 주세요.'), findsOneWidget);
      fx.failFavoriteStatus = false;
      await tester.tap(find.byTooltip('즐겨찾기 등록'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('즐겨찾기 해제'), findsOneWidget);
      expect(fx.requests.skip(start).map((r) => r.method), [
        'POST',
        'GET',
        'GET',
      ]);
      await _capture(tester, '08-errors/05-timeout-reconciled');
    },
  );

  testWidgets(
    'integrated rating validates, preserves draft and syncs bookmark',
    (tester) async {
      final fx = _Doubles();
      addTearDown(fx.dispose);
      await _mount(tester, fx);
      fx.router.push('/movies/101');
      await tester.pumpAndSettle();
      await tester.tap(find.text('평점 남기기'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.star_border).at(3));
      final field = find.byType(TextField);
      await tester.enterText(field, '기억에 남는 장면');
      await tester.tap(find.text('즐겨찾기에도 추가'));
      await tester.pumpAndSettle();
      await _capture(tester, '10-challenge-rating/01-checkbox');
      fx.recordError = 'COMMON400';
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(find.text('기억에 남는 장면'), findsOneWidget);
      expect(find.text('테스트 오류'), findsOneWidget);
      await _capture(tester, '10-challenge-rating/02-draft-retained');
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(fx.requests.lastWhere((r) => r.path == '/movie-records').data, {
        'movieId': 101,
        'score': 4,
        'comment': '기억에 남는 장면',
        'addToFavorites': true,
      });
      expect(find.byTooltip('즐겨찾기 해제'), findsOneWidget);
      expect(find.text('평점을 저장했습니다.'), findsOneWidget);
      await _capture(tester, '10-challenge-rating/03-saved');
    },
  );

  test('authorization and logs are scoped to their expected origin', () async {
    final fx = _Doubles();
    addTearDown(fx.dispose);
    await fx.auth.restoreSession();
    final observed = <RequestOptions>[];
    fx.protected.interceptors.insert(
      fx.protected.interceptors.length - 1,
      InterceptorsWrapper(
        onRequest: (req, handler) {
          observed.add(req);
          _success(req, handler, null);
        },
      ),
    );
    await fx.protected.post('/movie-records');
    await fx.protected.get('https://another.example.test/favorites');
    await fx.protected.get('/members/1/ratings');
    expect(observed[0].headers['Authorization'], 'Bearer fixture-session-a');
    expect(observed[0].followRedirects, isFalse);
    expect(observed[1].headers['Authorization'], isNull);
    expect(observed[2].headers['Authorization'], isNull);

    dotenv.loadFromString(envString: 'TMDB_ACCESS_TOKEN=fixture-tmdb-token');
    final lines = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) {
      if (message != null) lines.add(message);
    };
    addTearDown(() => debugPrint = originalDebugPrint);
    final tmdb = createTmdbClient();
    addTearDown(() => tmdb.close(force: true));
    tmdb.interceptors.add(
      InterceptorsWrapper(
        onRequest: (req, handler) {
          observed.add(req);
          _respond(req, handler, {});
        },
      ),
    );
    await tmdb.get('/movie/popular');
    await tmdb.get('https://another.example.test/movie/popular');
    expect(observed[3].headers['Authorization'], 'Bearer fixture-tmdb-token');
    expect(observed[3].followRedirects, isFalse);
    expect(observed[4].headers['Authorization'], isNull);
    expect(
      lines.any((line) => line.contains('Authorization: Bearer ***')),
      isTrue,
    );
    expect(lines.any((line) => line.contains('fixture-tmdb-token')), isFalse);
    expect(lines.any((line) => line.contains('fixture-session-a')), isFalse);
  });
}
