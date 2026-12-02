import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../services/api_service.dart';
import '../services/app_storage.dart';
import '../widgets/common.dart';
import 'match_details_screen.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  late Future<List<MatchItem>> _matches;
  late Future<List<TeamItem>> _teams;

  @override
  void initState() { super.initState(); _load(); }
  void _load() {
    _matches = _loadFavoriteMatches();
    _teams = _loadFavoriteTeams();
  }

  Future<List<MatchItem>> _loadFavoriteMatches() async {
    final ids = await AppStorage.favoriteMatches();
    final results = await Future.wait(ids.map((id) async {
      try { return await ApiService.instance.matchDetails(id); } catch (_) { return null; }
    }));
    return results.whereType<MatchItem>().toList();
  }

  Future<List<TeamItem>> _loadFavoriteTeams() async {
    final ids = await AppStorage.favoriteTeams();
    if (ids.isEmpty) return const [];
    final teams = await ApiService.instance.teams();
    return teams.where((t) => ids.contains(t.id)).toList();
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () async => setState(_load),
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text('المفضلة', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 18),
          const SectionHeading('المباريات المحفوظة'),
          FutureBuilder<List<MatchItem>>(
            future: _matches,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
              if (snapshot.hasError) return Text('${snapshot.error}', style: const TextStyle(color: mpMuted));
              final rows = snapshot.data ?? [];
              if (rows.isEmpty) return const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('لم تحفظ أي مباراة بعد.', style: TextStyle(color: mpMuted)));
              return Column(children: rows.map((m) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: MatchCard(match: m, onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => MatchDetailsScreen(matchId: m.id)))),
              )).toList());
            },
          ),
          const SizedBox(height: 18),
          const SectionHeading('المنتخبات المحفوظة'),
          FutureBuilder<List<TeamItem>>(
            future: _teams,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) return const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
              final teams = snapshot.data ?? [];
              if (teams.isEmpty) return const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('لم تحفظ أي منتخب بعد.', style: TextStyle(color: mpMuted)));
              return Column(children: teams.map((t) => Card(child: ListTile(
                leading: TeamBadge(name: t.name, logo: t.logo),
                title: Text(t.name),
                subtitle: Text(t.categoryCode),
                trailing: IconButton(icon: const Icon(Icons.star_rounded, color: Color(0xFFFFC857)), onPressed: () async { await AppStorage.toggleFavoriteTeam(t.id); setState(_load); }),
              ))).toList());
            },
          ),
        ]),
      );
}
