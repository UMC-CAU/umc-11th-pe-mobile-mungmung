import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/about_view_model.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const routePath = '/my/about';

  static const _tmdbAttribution =
      'This product uses the TMDB API but is not endorsed or certified by TMDB.';

  @override
  Widget build(BuildContext context) {
    final versionLabel = context.watch<AboutViewModel>().versionLabel;

    return Scaffold(
      appBar: AppBar(title: const Text('앱 정보')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(28, 72, 28, 32),
          children: [
            Center(
              child: Image.asset(
                'assets/logos/movielog_logo.png',
                width: 92,
                height: 92,
                semanticLabel: 'MovieLog 로고',
              ),
            ),
            const SizedBox(height: 48),
            const Text(
              'MovieLog',
              textAlign: TextAlign.center,
              style: AppTextStyles.titleLarge,
            ),
            const SizedBox(height: 10),
            Text(
              '버전 $versionLabel',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.gray),
            ),
            const SizedBox(height: 52),
            _TmdbAttributionCard(attribution: _tmdbAttribution),
            const SizedBox(height: 44),
            const Text('오픈소스 라이선스', style: AppTextStyles.titleMedium),
            const SizedBox(height: 18),
            const Text(
              'Manrope · Material Symbols',
              style: AppTextStyles.bodyMedium,
            ),
            const SizedBox(height: 48),
            const Text(
              '영화 데이터와 이미지의 출처는 TMDB입니다.',
              style: AppTextStyles.bodyMedium,
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: 'MovieLog',
                ),
                child: const Text('Flutter 및 패키지 라이선스 보기'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TmdbAttributionCard extends StatelessWidget {
  const _TmdbAttributionCard({required this.attribution});

  final String attribution;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.lightviolet),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '영화 정보 · TMDB',
            style: AppTextStyles.titleMedium.copyWith(
              color: AppColors.violet,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          // TMDB logo asset will be restored from the supplied official asset pack.
          // The current tmdb_logo.png is byte-for-byte identical to MovieLog's logo,
          // so do not present it as TMDB branding.
          Text(
            'TMDB',
            style: AppTextStyles.titleMedium.copyWith(
              color: AppColors.gray,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            attribution,
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.gray),
          ),
          const SizedBox(height: 8),
          const SelectableText(
            'https://www.themoviedb.org',
            style: AppTextStyles.bodySmall,
          ),
        ],
      ),
    );
  }
}
