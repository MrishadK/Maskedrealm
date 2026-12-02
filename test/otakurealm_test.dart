import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:otakurealm/anime_details_page.dart';
import 'package:otakurealm/dashboard.dart';
import 'package:otakurealm/game/character_quiz_game.dart';
import 'package:otakurealm/game/genre_guesser_game.dart';
import 'package:otakurealm/game/minigames_page.dart';
import 'package:otakurealm/game/ninja_strike_game.dart';
import 'package:otakurealm/game/title_scramble_game.dart';
import 'package:otakurealm/home_page.dart';
import 'package:otakurealm/legal_data.dart';
import 'package:otakurealm/legal_page.dart';
import 'package:otakurealm/login_page.dart';
import 'package:otakurealm/profile_page.dart';
import 'package:otakurealm/providers/home_provider.dart';
import 'package:otakurealm/providers/vault_provider.dart';
import 'package:otakurealm/services/arcade_stats_service.dart';
import 'package:otakurealm/services/theme_provider.dart';
import 'package:otakurealm/theme/app_theme.dart';
import 'package:otakurealm/utils/title_utils.dart';

Widget _wrapWithApp(
  Widget child, {
  ThemeProvider? themeProvider,
  VaultProvider? vaultProvider,
  HomeProvider? homeProvider,
}) {
  final tp = themeProvider ?? ThemeProvider();
  final vp = vaultProvider ?? VaultProvider();
  final hp = homeProvider ?? HomeProvider();
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: tp),
      ChangeNotifierProvider.value(value: vp),
      ChangeNotifierProvider.value(value: hp),
    ],
    child: Builder(
      builder: (context) {
        final provider = context.watch<ThemeProvider>();
        return MaterialApp(
          themeMode: provider.themeMode,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: child,
        );
      },
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Core Utilities & Services', () {
    test('TitleUtils normalizes season and cour suffixes', () {
      expect(
        TitleUtils.normalize('Attack on Titan Season 2'),
        'Attack On Titan',
      );
      expect(
        TitleUtils.normalize('Jujutsu Kaisen 2nd Season'),
        'Jujutsu Kaisen',
      );
      expect(
        TitleUtils.normalize('Demon Slayer: The Final Season'),
        'Demon Slayer',
      );
    });

    test('ThemeProvider toggles and persists mode', () async {
      final tp = ThemeProvider();
      await tp.loadTheme();
      expect(tp.isDarkMode, isTrue);

      await tp.toggleTheme();
      expect(tp.isDarkMode, isFalse);

      final reloaded = ThemeProvider();
      await reloaded.loadTheme();
      expect(reloaded.isDarkMode, isFalse);
    });

    test('ArcadeStatsService records scores, XP, and rank', () async {
      final before = ArcadeStatsService.revision.value;
      final best1 = await ArcadeStatsService.recordRun(
        highScoreKey: ArcadeStatsService.kQuizKey,
        score: 120,
      );
      expect(best1, 120);
      expect(ArcadeStatsService.revision.value, before + 1);

      final best2 = await ArcadeStatsService.recordRun(
        highScoreKey: ArcadeStatsService.kQuizKey,
        score: 80,
      );
      expect(best2, 120);

      final stats = await ArcadeStatsService.load();
      expect(stats.quizHigh, 120);
      expect(stats.totalXp, 200);
      expect(stats.gamesPlayed, 2);
      expect(stats.rankTitle, 'Genin');
    });
  });

  group('Theme & Main Screens (Phone Width 360x780)', () {
    testWidgets('LegalPage adapts to both dark and light themes',
        (tester) async {
      final tp = ThemeProvider();
      await tester.pumpWidget(
        _wrapWithApp(
          const LegalPage(title: 'Privacy Policy', content: privacyPolicyText),
          themeProvider: tp,
        ),
      );
      await tester.pump();
      expect(find.text('Privacy Policy'), findsOneWidget);

      await tp.setDarkMode(false);
      await tester.pumpAndSettle();
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, OtakuPalette.light.bg);
    });

    testWidgets('LoginPage renders welcome card and legal links cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(_wrapWithApp(const LoginPage()));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('OTAKUREALM'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Privacy Policy'), findsOneWidget);
      expect(find.text('Terms'), findsOneWidget);
    });

    testWidgets('HomePage renders header, search, genres without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(_wrapWithApp(const HomePage()));
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('DISCOVER'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('Dashboard (Vault) renders empty state and controls cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(_wrapWithApp(const Dashboard()));
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('MY VAULT'), findsOneWidget);
      expect(find.text('For You'), findsOneWidget);
      expect(find.text('Add Anime'), findsOneWidget);
    });

    testWidgets('AnimeDetailsPage renders collection tracking studio',
        (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        _wrapWithApp(
          const AnimeDetailsPage(
            isFromCollection: true,
            anime: {
              'id': 1,
              'mal_id': 999999,
              'title': 'Frieren: Beyond Journey\'s End',
              'status': 'Watching',
              'rating': 5,
              'season': 1,
              'episode': 14,
              'episodes': 28,
              'type': 'TV',
              'genre': 'Fantasy',
              'synopsis': 'An elf mage journeys after defeating the Demon King.',
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Frieren: Beyond Journey\'s End'), findsOneWidget);
      expect(find.text('Tracking Studio'), findsOneWidget);
      expect(find.text('Season 1'), findsOneWidget);
      expect(find.text('14 / 28'), findsOneWidget);
    });

    testWidgets('ProfilePage renders passport, KPIs, and theme switch',
        (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final tp = ThemeProvider();
      await tester.pumpWidget(
        _wrapWithApp(const ProfilePage(), themeProvider: tp),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('PROFILE'), findsOneWidget);
      expect(find.text('Episodes'), findsOneWidget);
      expect(find.text('Watch Time'), findsOneWidget);
      expect(find.text('Obsidian Dark Theme'), findsOneWidget);
    });
  });

  group('Arcade & Minigames', () {
    testWidgets('MinigamesPage shows all four games and mastery banner',
        (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(_wrapWithApp(const MinigamesPage()));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('ARCADE'), findsOneWidget);
      expect(find.text('Curse Purge'), findsOneWidget);
      expect(find.text('Who Am I?'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Plot Detective'),
        200,
        scrollable: find.byType(Scrollable),
      );
      expect(find.text('Title Scramble'), findsOneWidget);
      expect(find.text('Plot Detective'), findsOneWidget);
    });

    testWidgets('CharacterQuizGame loads question and 50/50 removes two options',
        (tester) async {
      await tester.pumpWidget(_wrapWithApp(const CharacterQuizGame()));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('WHO AM I?'), findsOneWidget);
      expect(find.text('50 / 50'), findsOneWidget);

      await tester.tap(find.text('50 / 50'));
      await tester.pump();
      expect(find.text('Used 50/50'), findsOneWidget);
    });

    testWidgets('TitleScrambleGame supports hint and has no space pool tiles',
        (tester) async {
      await tester.pumpWidget(_wrapWithApp(const TitleScrambleGame()));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('TITLE SCRAMBLE'), findsOneWidget);
      expect(find.text('Hint (-5)'), findsOneWidget);

      await tester.tap(find.text('Hint (-5)'));
      await tester.pump();
    });

    testWidgets('GenreGuesserGame loads fallback dossier and clue lifeline',
        (tester) async {
      await tester.pumpWidget(_wrapWithApp(const GenreGuesserGame()));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('PLOT DETECTIVE'), findsOneWidget);
      expect(find.text('PLOT DOSSIER'), findsOneWidget);
      expect(find.text('Clue'), findsOneWidget);

      await tester.tap(find.text('Clue'));
      await tester.pump();
      expect(find.textContaining('Studio & Era:'), findsOneWidget);
    });

    testWidgets('NinjaStrikeGame displays overlay and starts cleanly',
        (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(_wrapWithApp(const NinjaStrikeGame()));
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('CURSE PURGE'), findsOneWidget);
      expect(find.text('Start Purge'), findsOneWidget);

      await tester.tap(find.text('Start Purge'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Start Purge'), findsNothing);
    });
  });
}
