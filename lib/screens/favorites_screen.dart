import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:movielog/screens/profile_screen.dart';
import 'package:movielog/view_models/favorites_view_model.dart';
import 'package:movielog/view_models/load_phase.dart';
import 'package:movielog/widgets/movielog_button.dart';
import 'package:movielog/widgets/tmdb_movie_card.dart';
import 'package:movielog/widgets/tmdb_poster_image.dart';
import 'package:provider/provider.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<FavoritesViewModel>();
    return Scaffold(
      appBar: const CommonAppBar(title: '내 즐겨찾기', centerTitle: true),
      body: SafeArea(
        child: switch (vm.phase) {
          LoadPhase.idle ||
          LoadPhase.loading => const Center(child: CircularProgressIndicator()),
          LoadPhase.empty => const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.bookmark_border, size: 32),
                SizedBox(height: 18),
                Text('아직 즐겨찾기한 영화가 없습니다.'),
                SizedBox(height: 8),
                Text('영화 상세에서 북마크를 눌러보세요.'),
              ],
            ),
          ),
          LoadPhase.error => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('즐겨찾기를 불러오지 못했습니다.'),
                const SizedBox(height: 16),
                MovieLogButton(
                  label: '다시 시도',
                  width: 220,
                  onPressed: vm.refresh,
                ),
              ],
            ),
          ),
          LoadPhase.success => RefreshIndicator(
            onRefresh: vm.refresh,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: vm.items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final (:favorite, :movie) = vm.items[i];
                final id = favorite.movieId;
                if (movie == null) {
                  return Card(
                    child: ListTile(
                      leading: const TmdbPosterImage(
                        posterPath: null,
                        width: 48,
                        height: 54,
                      ),
                      title: Text('영화 #$id'),
                      subtitle: const Text('영화 정보를 불러오지 못했습니다.'),
                      trailing: vm.isRetrying(id)
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : IconButton(
                              tooltip: '정보 다시 불러오기',
                              onPressed: () => vm.retryMovie(id),
                              icon: const Icon(Icons.refresh),
                            ),
                    ),
                  );
                }
                return TmdbMovieCard(
                  movie: movie,
                  horizontal: true,
                  caption: '즐겨찾기한 영화',
                  onOpen: () async {
                    final route = '/my/favorites/$id';
                    await context.push<void>(route, extra: movie);
                    if (context.mounted) await vm.refresh();
                  },
                );
              },
            ),
          ),
        },
      ),
    );
  }
}
