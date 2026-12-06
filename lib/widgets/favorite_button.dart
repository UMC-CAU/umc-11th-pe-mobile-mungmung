import 'package:flutter/material.dart';
import 'package:movielog/view_models/favorite_detail_view_model.dart';

class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key, required this.viewModel});

  final FavoriteDetailViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final busy = vm.isLoading || vm.isSaving;
    final favorite = vm.isFavorite;
    final label = favorite == null
        ? '즐겨찾기 다시 확인'
        : favorite
        ? '즐겨찾기 해제'
        : '즐겨찾기 등록';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: 56,
          child: IconButton.outlined(
            tooltip: label,
            style: IconButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.primary,
              side: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: busy
                ? null
                : favorite == null
                ? vm.load
                : vm.toggle,
            icon: busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    favorite == true ? Icons.bookmark : Icons.bookmark_border,
                  ),
          ),
        ),
        const SizedBox(height: 4),
        Text('즐겨찾기', style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
