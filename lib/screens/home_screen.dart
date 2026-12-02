import 'dart:async';

import 'package:flutter/material.dart';

import '../app_config.dart';

import '../models/app_models.dart';
import '../services/api_service.dart';
import '../services/app_storage.dart';
import '../widgets/common.dart';
import 'match_details_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  DateTime _day = DateTime.now();
  String _category = '';
  late Future<List<MatchItem>> _future;
  Set<int> _favorites = {};
  List<TeamCategory> _availableCategories = TeamCategory.all;
  List<MatchItem> _liveMatches = [];
  Timer? _liveTimer;

  @override
  void initState() {
    super.initState();
    _load();
    ApiService.instance.categories().then((items) { if (mounted) setState(() => _availableCategories = items); });
    if (AppConfig.apiConfigured) {
      _refreshLive();
      _liveTimer = Timer.periodic(const Duration(seconds: 3), (_) => _refreshLive());
    }
    AppStorage.favoriteMatches().then((value) { if (mounted) setState(() => _favorites = value); });
  }

  void _load() => _future = ApiService.instance.matches(date: _day, categoryCode: _category);

  Future<void> _refreshLive() async {
    try {
      final rows = await ApiService.instance.liveMatches(categoryCode: _category);
      if (mounted) setState(() => _liveMatches = rows);
    } catch (_) {}
  }

  @override
  void dispose() { _liveTimer?.cancel(); super.dispose(); }

  Future<void> _refresh() async {
    setState(_load);
    await Future.wait([_future, _refreshLive()]);
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _hero(),
            const SizedBox(height: 22),
            Row(children: [
              Expanded(child: Text('جدول المنتخبات', style: Theme.of(context).textTheme.titleLarge)),
              TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const MatchDetailsPlaceholderInfo())), child: const Text('المصدر والبيانات')),
            ]),
            const SizedBox(height: 10),
            SizedBox(height: 40, child: ListView(scrollDirection: Axis.horizontal, children: [
              CategoryChip(label: 'الكل', selected: _category.isEmpty, onTap: () => _changeCategory('')),
              ..._availableCategories.map((c) => CategoryChip(label: c.title, selected: _category == c.code, onTap: () => _changeCategory(c.code))),
            ])),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: Text(_sameDay(_day, DateTime.now()) ? 'مباريات اليوم' : 'مباريات الغد', style: Theme.of(context).textTheme.titleMedium)),
              TextButton(onPressed: () => setState(() { _day = _day.add(const Duration(days: 1)); _load(); }), child: const Text('غداً')),
              TextButton(onPressed: () => setState(() { _day = DateTime.now(); _load(); }), child: const Text('اليوم')),
            ]),
            FutureBuilder<List<MatchItem>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()));
                if (snapshot.hasError) return EmptyState(title: 'البيانات غير متاحة', message: '${snapshot.error}', onRetry: _refresh);
                final baseMatches = snapshot.data ?? [];
                final includeLive = _sameDay(_day, DateTime.now());
                final merged = <int, MatchItem>{
                  for (final item in baseMatches) item.id: item,
                  if (includeLive) for (final item in _liveMatches) item.id: item,
                };
                final matches = merged.values.toList()..sort((a, b) {
                  if (a.isLive != b.isLive) return a.isLive ? -1 : 1;
                  return (a.kickoff ?? DateTime(2100)).compareTo(b.kickoff ?? DateTime(2100));
                });
                if (matches.isEmpty) return const EmptyState(title: 'لا توجد مباريات مسجلة', message: 'ستظهر هنا مباريات المنتخبات المغربية فور توفرها من مزوّد البيانات الرسمي.', icon: Icons.event_available_outlined);
                final live = matches.where((m) => m.isLive).toList();
                final rest = matches.where((m) => !m.isLive).toList();
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (live.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const Row(children: [Icon(Icons.circle, size: 8, color: mpRed), SizedBox(width: 7), Text('مباشر الآن', style: TextStyle(color: Color(0xFFFF7483), fontWeight: FontWeight.w800))]),
                    const SizedBox(height: 10),
                    ...live.map(_matchCard),
                  ],
                  if (rest.isNotEmpty) ...[
                    if (live.isNotEmpty) const SizedBox(height: 14),
                    ...rest.map(_matchCard),
                  ],
                ]);
              },
            ),
            const SizedBox(height: 20),
            _sourceNotice(),
          ],
        ),
      );

  Widget _hero() => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft,
              colors: [Color(0xFF74172A), Color(0xFF241923), Color(0xFF172832)]),
          border: Border.all(color: Colors.white.withValues(alpha: .08)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('ديما مغرب', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900, letterSpacing: -.5)),
          const SizedBox(height: 6),
          const Text('كل منتخباتنا الوطنية في مكان واحد', style: TextStyle(color: Color(0xFFE0D5D9))),
          const SizedBox(height: 18),
          Row(children: [
            _heroStat(Icons.flag_outlined, '12', 'فئة وطنية'),
            const SizedBox(width: 10),
            _heroStat(Icons.bolt_rounded, 'LIVE', 'متابعة مباشرة'),
            const SizedBox(width: 10),
            _heroStat(Icons.notifications_active_outlined, 'PUSH', 'تنبيهات'),
          ]),
        ]),
      );

  Widget _heroStat(IconData icon, String value, String label) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: .18), borderRadius: BorderRadius.circular(15)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 17, color: const Color(0xFFFFC857)),
            const SizedBox(height: 8),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            Text(label, style: const TextStyle(fontSize: 9, color: Color(0xFFD0C6CC))),
          ]),
        ),
      );

  Widget _sourceNotice() => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(color: mpCard, borderRadius: BorderRadius.circular(14)),
        child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.verified_outlined, size: 18, color: mpGreen),
          SizedBox(width: 9),
          Expanded(child: Text('نعرض بيانات تصل من الخادم المربوط بمزوّد النتائج. لا نُنشئ نتائج أو تشكيلات أو قنوات من عندنا.', style: TextStyle(fontSize: 11, color: mpMuted, height: 1.5))),
        ]),
      );

  Widget _matchCard(MatchItem match) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: MatchCard(
          match: match,
          isFavorite: _favorites.contains(match.id),
          onFavorite: () async {
            await AppStorage.toggleFavoriteMatch(match.id);
            final next = {..._favorites};
            if (!next.add(match.id)) next.remove(match.id);
            setState(() => _favorites = next);
          },
          onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => MatchDetailsScreen(matchId: match.id))),
        ),
      );

  void _changeCategory(String value) {
    setState(() { _category = value; _load(); });
    _refreshLive();
  }
  bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
}

class MatchDetailsPlaceholderInfo extends StatelessWidget {
  const MatchDetailsPlaceholderInfo({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('مصادر البيانات')),
        body: const Padding(padding: EdgeInsets.all(20), child: Text('لا يُعرض أي محتوى تجريبي. تظهر بيانات المباريات فقط بعد ربط الخادم بمزوّد البيانات وتفعيل مفاتيح الخدمة.')),
      );
}
