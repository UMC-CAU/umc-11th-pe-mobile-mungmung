import 'package:flutter/material.dart';
import 'package:movielog/view_models/paged_movies_view_model.dart';
import 'package:movielog/widgets/movielog_button.dart';

class MoviePageFooter extends StatelessWidget {
  const MoviePageFooter({
    super.key,
    required this.viewModel,
    required this.moreLabel,
    this.automatic = false,
  });

  final PagedMoviesViewModel viewModel;
  final String moreLabel;
  final bool automatic;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 12, 0, 20),
    child: switch ((
      viewModel.isLoadingMore,
      viewModel.loadMoreError,
      viewModel.hasMore,
      automatic,
    )) {
      (true, _, _, true) => const Center(
        child: CircularProgressIndicator(semanticsLabel: '다음 페이지 불러오는 중'),
      ),
      (true, _, _, false) => MovieLogButton(
        label: moreLabel,
        isLoading: true,
        onPressed: null,
      ),
      (_, true, _, _) => Column(
        children: [
          const Text('추가 영화 조회에 실패했습니다.'),
          const SizedBox(height: 12),
          MovieLogButton(
            label: '다음 페이지 다시 시도',
            width: double.infinity,
            onPressed: viewModel.loadNextPage,
          ),
        ],
      ),
      (_, _, true, false) => MovieLogButton(
        label: moreLabel,
        onPressed: viewModel.loadNextPage,
      ),
      (_, _, true, true) => const SizedBox.shrink(),
      _ => const Center(child: Text('모든 영화를 확인했습니다.')),
    },
  );
}
