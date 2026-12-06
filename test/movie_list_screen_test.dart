import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:movielog/screens/movie_list_screen.dart';
import 'package:movielog/view_models/paged_movies_view_model.dart';

import 'movie_list_view_model_test.dart' show ListMovieService, listPage;

Future<void> showList(WidgetTester tester, PagedMoviesViewModel vm) async {
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: vm,
      child: const MaterialApp(home: MoviesScreen(automatic: false)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('bottom sheet applies multiple IDs only after confirmation', (
    tester,
  ) async {
    final service = ListMovieService();
    final vm = PagedMoviesViewModel(service);
    addTearDown(vm.dispose);
    await vm.loadGenres();
    await vm.loadInitial();
    await showList(tester, vm);
    await tester.tap(find.byTooltip('장르 필터'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('genre-checkbox-18')));
    await tester.tap(find.byKey(const ValueKey('genre-checkbox-878')));
    expect(service.requests.length, 1);
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(service.requests.last.genres, [18, 878]);
    await tester.tap(find.widgetWithText(FilterChip, '전체'));
    await tester.pumpAndSettle();
    expect(service.requests.last.genres, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('manual footer retains cards and retries the failed page', (
    tester,
  ) async {
    final service = ListMovieService()
      ..respond = (page, _) async {
        if (page == 2) throw DioException(requestOptions: RequestOptions());
        return listPage([1, 2], totalPages: 2);
      };
    final vm = PagedMoviesViewModel(service);
    addTearDown(vm.dispose);
    await vm.loadInitial();
    await showList(tester, vm);
    await tester.tap(find.text('더 보기'));
    await tester.pumpAndSettle();
    expect(find.text('Movie 1'), findsOneWidget);
    expect(find.text('추가 영화 조회에 실패했습니다.'), findsOneWidget);
    service.respond = (page, _) async =>
        listPage([3], page: page, totalPages: 2);
    await tester.tap(find.text('다음 페이지 다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('Movie 3'), findsOneWidget);
    expect(find.text('모든 영화를 확인했습니다.'), findsOneWidget);
    expect(service.requests.map((request) => request.page), [1, 2, 2]);
    expect(tester.takeException(), isNull);
  });
}
