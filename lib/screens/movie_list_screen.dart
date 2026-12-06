import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:movielog/screens/profile_screen.dart';
import 'package:movielog/theme/app_colors.dart';
import 'package:movielog/view_models/paged_movies_view_model.dart';
import 'package:movielog/widgets/movie_page_body.dart';

class MoviesScreen extends StatefulWidget {
  const MoviesScreen({
    super.key,
    this.automatic = const bool.fromEnvironment(
      'MOVIE_INFINITE_SCROLL',
      defaultValue: true,
    ),
  });

  final bool automatic;

  @override
  State<MoviesScreen> createState() => _MoviesScreenState();
}

class _MoviesScreenState extends State<MoviesScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_checkScroll);
  }

  void _checkScroll() {
    if (_scroll.hasClients && _scroll.position.extentAfter <= 240) {
      _loadMoreOnScroll();
    }
  }

  void _loadMoreOnScroll() {
    if (!widget.automatic) return;
    final vm = context.read<PagedMoviesViewModel>();
    if (!vm.loadMoreError) vm.loadNextPage();
  }

  Future<void> _showGenreSheet(PagedMoviesViewModel viewModel) async {
    final selected = (viewModel.selectedGenreIds ?? <int>[]).toSet();
    final result = await showModalBottomSheet<List<int>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.warmWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: .6,
          minChildSize: .4,
          maxChildSize: .9,
          builder: (context, controller) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(top: 12, bottom: 18),
                  decoration: BoxDecoration(
                    color: const Color(0xFFCAC4D0),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  '장르 필터',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: Text(
                  '여러 장르를 선택할 수 있어요',
                  style: TextStyle(color: AppColors.gray),
                ),
              ),
              Expanded(
                child: Scrollbar(
                  controller: controller,
                  thumbVisibility: true,
                  child: ListView(
                    controller: controller,
                    children: [
                      for (final genre in viewModel.genres)
                        CheckboxListTile(
                          key: ValueKey('genre-checkbox-${genre.id}'),
                          title: Text(genre.name),
                          controlAffinity: ListTileControlAffinity.leading,
                          activeColor: AppColors.violet,
                          value: selected.contains(genre.id),
                          onChanged: (checked) => setSheetState(() {
                            checked == true
                                ? selected.add(genre.id)
                                : selected.remove(genre.id);
                          }),
                        ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () =>
                          Navigator.pop(sheetContext, selected.toList()),
                      child: const Text('확인'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && result != null) {
      await viewModel.loadInitial(genreIds: result);
    }
  }

  @override
  void dispose() {
    _scroll.removeListener(_checkScroll);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PagedMoviesViewModel>();
    final selected = vm.selectedGenreIds ?? const [];
    return Scaffold(
      appBar: CommonAppBar(
        title: '영화',
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: '장르 필터',
            icon: const Icon(Icons.filter_list, color: AppColors.violet),
            onPressed: vm.genres.isEmpty ? null : () => _showGenreSheet(vm),
          ),
          IconButton(
            tooltip: '영화 검색',
            icon: const Icon(Icons.search, color: AppColors.violet),
            onPressed: () => context.push('/movies/search'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                spacing: 8,
                children: [
                  FilterChip(
                    label: const Text('전체'),
                    selected: selected.isEmpty,
                    onSelected: (_) => vm.loadInitial(),
                  ),
                  for (final genre in vm.genres)
                    FilterChip(
                      key: ValueKey('genre-${genre.id}'),
                      label: Text(genre.name),
                      selected: selected.contains(genre.id),
                      onSelected: (checked) => vm.loadInitial(
                        genreIds: [
                          ...selected.where((id) => id != genre.id),
                          if (checked) genre.id,
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: NotificationListener<OverscrollNotification>(
                onNotification: (notification) {
                  if (notification.overscroll > 0) _loadMoreOnScroll();
                  return false;
                },
                child: RefreshIndicator(
                  onRefresh: () async {
                    await Future.wait([vm.reload(), vm.loadGenres()]);
                  },
                  child: MoviePageBody(
                    viewModel: vm,
                    controller: _scroll,
                    automatic: widget.automatic,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
