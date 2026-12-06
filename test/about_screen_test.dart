import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:movielog/data/services/app_info_service.dart';
import 'package:movielog/screens/about_screen.dart';
import 'package:movielog/theme/app_theme.dart';
import 'package:movielog/view_models/about_view_model.dart';
import 'package:provider/provider.dart';

class _FakeAppInfoService extends AppInfoService {
  @override
  Future<String> getVersionLabel() async => '1.0.0 (1)';
}

void main() {
  testWidgets('About screen shows version and TMDB attribution', (tester) async {
    tester.view.physicalSize = const Size(432, 960);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final viewModel = AboutViewModel(_FakeAppInfoService())..load();
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: viewModel,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const AboutScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('앱 정보'), findsOneWidget);
    expect(find.text('MovieLog'), findsOneWidget);
    expect(find.text('버전 1.0.0 (1)'), findsOneWidget);
    expect(find.text('영화 정보 · TMDB'), findsOneWidget);
    expect(
      find.text(
        'This product uses the TMDB API but is not endorsed or certified by TMDB.',
      ),
      findsOneWidget,
    );
    expect(find.text('영화 데이터와 이미지의 출처는 TMDB입니다.'), findsOneWidget);
    expect(find.text('Flutter 및 패키지 라이선스 보기'), findsOneWidget);

    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('../docs/verification/release-evidence/about-screen.png'),
    );
  });
}
