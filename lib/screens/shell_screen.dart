import 'package:flutter/material.dart';

import 'favorites_screen.dart';
import 'home_screen.dart';
import 'matches_screen.dart';
import 'news_screen.dart';
import 'notification_settings_screen.dart';
import 'teams_screen.dart';

class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  int _index = 0;
  final _pages = const [
    HomeScreen(),
    MatchesScreen(),
    TeamsScreen(),
    NewsScreen(),
    FavoritesScreen(),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: const Color(0xFFC8102E), borderRadius: BorderRadius.circular(11)),
              child: const Icon(Icons.sports_soccer_rounded, color: Colors.white, size: 21),
            ),
            const SizedBox(width: 10),
            const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('المغرب+', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
              Text('MOROCCO NATIONAL TEAMS', style: TextStyle(fontSize: 8, color: Color(0xFF8E9AA9), letterSpacing: 1.1)),
            ]),
          ]),
          actions: [
            IconButton(
              tooltip: 'إعدادات التنبيهات',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const NotificationSettingsScreen())),
              icon: const Icon(Icons.notifications_none_rounded),
            ),
            const SizedBox(width: 5),
          ],
        ),
        body: IndexedStack(index: _index, children: _pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (value) => setState(() => _index = value),
          backgroundColor: const Color(0xFF111923),
          indicatorColor: const Color(0xFFC8102E).withValues(alpha: .18),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'الرئيسية'),
            NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'المباريات'),
            NavigationDestination(icon: Icon(Icons.shield_outlined), selectedIcon: Icon(Icons.shield), label: 'المنتخبات'),
            NavigationDestination(icon: Icon(Icons.article_outlined), selectedIcon: Icon(Icons.article), label: 'الأخبار'),
            NavigationDestination(icon: Icon(Icons.star_outline_rounded), selectedIcon: Icon(Icons.star_rounded), label: 'المفضلة'),
          ],
        ),
      );
}
