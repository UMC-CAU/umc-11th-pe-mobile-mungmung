import 'dart:async';

import 'package:flutter/material.dart';
import 'package:movielog/screens/profile_screen.dart';
import 'package:movielog/view_models/paged_movies_view_model.dart';
import 'package:movielog/widgets/movie_page_body.dart';
import 'package:provider/provider.dart';

class MovieSearchScreen extends StatefulWidget {
  const MovieSearchScreen({super.key});

  @override
  State<MovieSearchScreen> createState() => _MovieSearchScreenState();
}

class _MovieSearchScreenState extends State<MovieSearchScreen> {
  final _input = TextEditingController();
  Timer? _debounce;

  void _search(String input) =>
      context.read<PagedMoviesViewModel>().loadInitial(query: input);

  void _onChanged(String input) {
    _debounce?.cancel();
    final query = input.trim();
    final vm = context.read<PagedMoviesViewModel>();
    if (vm.query.isNotEmpty && vm.query != query) {
      vm.loadInitial(query: '');
    }
    if (query.isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted && query != vm.query) _search(query);
    });
  }

  void _submit(String value) {
    _debounce?.cancel();
    FocusScope.of(context).unfocus();
    _search(value);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const CommonAppBar(title: '영화 검색', centerTitle: true),
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _input,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              onSubmitted: _submit,
              decoration: InputDecoration(
                hintText: '영화 제목',
                border: const OutlineInputBorder(),
                suffixIcon: TextButton(
                  onPressed: () => _submit(_input.text),
                  child: const Text('검색'),
                ),
              ),
            ),
          ),
          Expanded(
            child: MoviePageBody(
              viewModel: context.watch<PagedMoviesViewModel>(),
            ),
          ),
        ],
      ),
    ),
  );
}
