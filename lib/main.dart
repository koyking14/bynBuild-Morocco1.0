import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_navigation.dart';
import 'screens/match_details_screen.dart';
import 'screens/shell_screen.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.initialize();
  runApp(const MoroccoPlusApp());
  WidgetsBinding.instance.addPostFrameCallback((_) {
    NotificationService.instance.openPendingNavigation();
  });
}

class MoroccoPlusApp extends StatelessWidget {
  const MoroccoPlusApp({super.key});

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFF0C1118);
    const surface = Color(0xFF151D27);
    const red = Color(0xFFC8102E);
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'المغرب+',
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: background,
        colorScheme: const ColorScheme.dark(
          primary: red,
          secondary: Color(0xFF16865B),
          surface: surface,
          error: Color(0xFFFF5A67),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: background,
          foregroundColor: Colors.white,
          centerTitle: false,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: surface,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
        dividerColor: Colors.white.withValues(alpha: .08),
        textTheme: const TextTheme(
          headlineSmall: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -.3),
          titleLarge: TextStyle(fontWeight: FontWeight.w800),
          titleMedium: TextStyle(fontWeight: FontWeight.w700),
          bodyMedium: TextStyle(height: 1.5, color: Color(0xFFD8DEE8)),
          bodySmall: TextStyle(color: Color(0xFF8E9AA9), height: 1.4),
        ),
      ),
      onGenerateRoute: (settings) {
        final name = settings.name ?? '';
        final match = RegExp(r'^/match/(\d+)$').firstMatch(name);
        if (match != null) {
          return MaterialPageRoute<void>(
            builder: (_) => MatchDetailsScreen(matchId: int.parse(match.group(1)!)),
          );
        }
        return MaterialPageRoute<void>(builder: (_) => const ShellScreen());
      },
      home: const ShellScreen(),
    );
  }
}
