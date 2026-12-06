import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:movielog/view_models/load_phase.dart';
import 'package:movielog/view_models/paged_movies_view_model.dart';
import 'package:movielog/widgets/movie_page_footer.dart';
import 'package:movielog/widgets/movielog_button.dart';
import 'package:movielog/widgets/tmdb_movie_card.dart';

class MoviePageBody extends StatelessWidget {
  const MoviePageBody({
    super.key,
    required this.viewModel,
    this.controller,
    this.automatic = false,
  });

  final PagedMoviesViewModel viewModel;
  final ScrollController? controller;
  final bool automatic;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final search = vm.searchMode;
    switch (vm.phase) {
      case LoadPhase.idle:
        return const Center(child: Text('영화 제목을 입력해 주세요.'));
      case LoadPhase.loading:
        return const Center(child: CircularProgressIndicator());
      case LoadPhase.empty:
        return Center(child: Text(search ? '검색 결과가 없습니다.' : '표시할 영화가 없습니다.'));
      case LoadPhase.error:
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(search ? '검색 결과를 불러오지 못했습니다.' : '영화를 불러오지 못했습니다.'),
              const SizedBox(height: 16),
              MovieLogButton(label: '다시 시도', width: 220, onPressed: vm.reload),
            ],
          ),
        );
      case LoadPhase.success:
        return ListView.separated(
          controller: controller,
          primary: false,
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          itemCount: vm.movies.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (_, index) => index == vm.movies.length
              ? MoviePageFooter(
                  viewModel: vm,
                  moreLabel: search ? '검색 결과 더 보기' : '더 보기',
                  automatic: automatic,
                )
              : TmdbMovieCard(
                  movie: vm.movies[index],
                  horizontal: true,
                  onOpen: search
                      ? () {
                          final movie = vm.movies[index];
                          context.push(
                            '/movies/search/${movie.id}',
                            extra: movie,
                          );
                        }
                      : null,
                ),
        );
    }
  }
}
