import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../services/api_service.dart';
import '../services/app_storage.dart';
import '../widgets/common.dart';
import 'team_details_screen.dart';

class TeamsScreen extends StatefulWidget {
  const TeamsScreen({super.key});
  @override
  State<TeamsScreen> createState() => _TeamsScreenState();
}

class _TeamsScreenState extends State<TeamsScreen> {
  late Future<List<TeamItem>> _future;
  String _selected = '';
  Set<int> _favorites = {};

  @override
  void initState() {
    super.initState();
    _future = ApiService.instance.teams();
    AppStorage.favoriteTeams().then((value) { if (mounted) setState(() => _favorites = value); });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<TeamItem>>(
        future: _future,
        builder: (context, snapshot) {
          final teams = snapshot.data ?? [];
          final knownCodes = TeamCategory.all.map((e) => e.code).toSet();
          final extraCodes = teams.map((e) => e.categoryCode).where((e) => e.isNotEmpty && !knownCodes.contains(e)).toSet();
          final categories = [
            ...TeamCategory.all,
            ...extraCodes.map((e) => TeamCategory(e, e.replaceAll('_', ' '), 'فئة أضافها مزوّد البيانات')),
          ];
          final visible = _selected.isEmpty ? teams : teams.where((t) => t.categoryCode == _selected).toList();
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text('المنتخبات الوطنية', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            const Text('جميع فئات كرة القدم المغربية التي يدعمها مزوّد البيانات المرتبط.', style: TextStyle(color: mpMuted)),
            const SizedBox(height: 16),
            SizedBox(height: 42, child: ListView(scrollDirection: Axis.horizontal, children: [
              CategoryChip(label: 'الكل', selected: _selected.isEmpty, onTap: () => setState(() => _selected = '')),
              ...categories.map((c) => CategoryChip(label: c.title, selected: _selected == c.code, onTap: () => setState(() => _selected = c.code))),
            ])),
            const SizedBox(height: 14),
            if (snapshot.connectionState == ConnectionState.waiting) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
            else if (snapshot.hasError) EmptyState(title: 'تعذر تحميل المنتخبات', message: '${snapshot.error}', onRetry: () => setState(() => _future = ApiService.instance.teams()))
            else if (visible.isEmpty) EmptyState(
              title: 'لا توجد بيانات لهذه الفئة',
              message: 'لم يربط الخادم فريقاً موثقاً بهذه الفئة بعد. لا نعرض أسماء لاعبين أو مدربين غير مؤكدة.',
              icon: Icons.shield_outlined,
            )
            else ...visible.map((team) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => TeamDetailsScreen(team: team))),
                child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
                TeamBadge(name: team.name, logo: team.logo, size: 48),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(team.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(categories.firstWhere((c) => c.code == team.categoryCode, orElse: () => TeamCategory(team.categoryCode, team.categoryCode, '')).title,
                      style: const TextStyle(color: mpMuted, fontSize: 11)),
                  if (team.coach.isNotEmpty) Text('المدرب: ${team.coach}', style: const TextStyle(color: mpMuted, fontSize: 11)),
                ])),
                IconButton(
                  onPressed: () async {
                    await AppStorage.toggleFavoriteTeam(team.id);
                    final next = {..._favorites};
                    if (!next.add(team.id)) next.remove(team.id);
                    setState(() => _favorites = next);
                  },
                  icon: Icon(_favorites.contains(team.id) ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: _favorites.contains(team.id) ? const Color(0xFFFFC857) : mpMuted),
                ),
              ])))),
            )),
          ]);
        },
      );
}
