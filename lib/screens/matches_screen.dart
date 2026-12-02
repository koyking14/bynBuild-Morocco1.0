import 'dart:async';

import 'package:flutter/material.dart';

import '../app_config.dart';

import '../models/app_models.dart';
import '../services/api_service.dart';
import '../widgets/common.dart';
import 'match_details_screen.dart';

class MatchesScreen extends StatefulWidget {
  const MatchesScreen({super.key});
  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  DateTime _date = DateTime.now();
  String _category = '';
  String _searchText = '';
  late Future<List<MatchItem>> _future;
  List<MatchItem> _liveMatches = [];
  List<TeamCategory> _availableCategories = TeamCategory.all;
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
  }

  @override
  void dispose() { _liveTimer?.cancel(); super.dispose(); }

  void _load() => _future = ApiService.instance.matches(date: _date, categoryCode: _category);

  Future<void> _refreshLive() async {
    final now = DateTime.now();
    if (_date.year != now.year || _date.month != now.month || _date.day != now.day) {
      if (mounted && _liveMatches.isNotEmpty) setState(() => _liveMatches = []);
      return;
    }
    try {
      final rows = await ApiService.instance.liveMatches(categoryCode: _category);
      if (mounted) setState(() => _liveMatches = rows);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Expanded(child: Text('تقويم المباريات', style: Theme.of(context).textTheme.headlineSmall)),
          IconButton.filledTonal(onPressed: _pickDate, icon: const Icon(Icons.calendar_month)),
        ]),
        const SizedBox(height: 8),
        Card(child: Padding(padding: const EdgeInsets.all(15), child: Row(children: [
          const Icon(Icons.event_outlined, color: mpRed),
          const SizedBox(width: 10),
          Expanded(child: Text('${_date.day.toString().padLeft(2, '0')}/${_date.month.toString().padLeft(2, '0')}/${_date.year}', style: const TextStyle(fontWeight: FontWeight.w800))),
          TextButton(onPressed: () => _setDate(DateTime.now()), child: const Text('اليوم')),
          TextButton(onPressed: () => _setDate(DateTime.now().add(const Duration(days: 1))), child: const Text('غداً')),
        ]))),
        const SizedBox(height: 12),
        TextField(
          onChanged: (value) => setState(() => _searchText = value.trim().toLowerCase()),
          decoration: InputDecoration(
            hintText: 'ابحث بالبطولة أو المنتخب',
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: mpCard,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(height: 42, child: ListView(scrollDirection: Axis.horizontal, children: [
          CategoryChip(label: 'كل الفئات', selected: _category.isEmpty, onTap: () => _setCategory('')),
          ..._availableCategories.map((c) => CategoryChip(label: c.title, selected: _category == c.code, onTap: () => _setCategory(c.code))),
        ])),
        const SizedBox(height: 14),
        FutureBuilder<List<MatchItem>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Padding(padding: EdgeInsets.all(35), child: Center(child: CircularProgressIndicator()));
            if (snapshot.hasError) return EmptyState(title: 'تعذر تحميل التقويم', message: '${snapshot.error}', onRetry: () => setState(_load));
            final base = snapshot.data ?? [];
            final merged = <int, MatchItem>{for (final item in base) item.id: item, for (final item in _liveMatches) item.id: item};
            final rows = merged.values.where((m) {
              if (_searchText.isEmpty) return true;
              final searchable = '${m.competition} ${m.round} ${m.homeName} ${m.awayName}'.toLowerCase();
              return searchable.contains(_searchText);
            }).toList()..sort((a, b) {
              if (a.isLive != b.isLive) return a.isLive ? -1 : 1;
              return (a.kickoff ?? DateTime(2100)).compareTo(b.kickoff ?? DateTime(2100));
            });
            if (rows.isEmpty) return const EmptyState(title: 'لا توجد مباريات في هذا التاريخ', message: 'غيّر التاريخ أو الفئة. لن تظهر مباريات الأندية في هذا التطبيق.', icon: Icons.calendar_today_outlined);
            return Column(children: rows.map((m) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: MatchCard(match: m, onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => MatchDetailsScreen(matchId: m.id)))),
            )).toList());
          },
        ),
      ]);

  Future<void> _pickDate() async {
    final selected = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(2035), locale: const Locale('ar'));
    if (selected != null) _setDate(selected);
  }

  void _setDate(DateTime date) { setState(() { _date = date; _load(); }); _refreshLive(); }
  void _setCategory(String value) { setState(() { _category = value; _load(); }); _refreshLive(); }
}
