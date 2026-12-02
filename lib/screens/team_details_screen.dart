import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../services/api_service.dart';
import '../widgets/common.dart';
import 'match_details_screen.dart';

class TeamDetailsScreen extends StatefulWidget {
  const TeamDetailsScreen({super.key, required this.team});
  final TeamItem team;
  @override
  State<TeamDetailsScreen> createState() => _TeamDetailsScreenState();
}

class _TeamDetailsScreenState extends State<TeamDetailsScreen> {
  late Future<Map<String, dynamic>> _future;
  @override
  void initState() { super.initState(); _future = ApiService.instance.teamDetails(widget.team.id); }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('ملف المنتخب')),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return EmptyState(title: 'بيانات المنتخب غير متاحة', message: '${snapshot.error}', onRetry: () => setState(() => _future = ApiService.instance.teamDetails(widget.team.id)));
            final data = snapshot.data ?? {};
            final coach = '${data['coach'] ?? widget.team.coach}';
            final players = data['players'] is List ? (data['players'] as List).whereType<Map>().toList() : <Map>[];
            final recent = data['recentMatches'] is List
                ? (data['recentMatches'] as List).whereType<Map>().map((e) => MatchItem.fromJson(Map<String, dynamic>.from(e))).toList()
                : <MatchItem>[];
            return ListView(padding: const EdgeInsets.all(16), children: [
              Card(child: Padding(padding: const EdgeInsets.all(17), child: Row(children: [
                TeamBadge(name: widget.team.name, logo: widget.team.logo, size: 64),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.team.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                  const SizedBox(height: 5),
                  Text(widget.team.categoryCode, style: const TextStyle(color: mpMuted, fontSize: 11)),
                  Text('المدرب: ${coach.isEmpty ? 'غير متاح' : coach}', style: const TextStyle(color: mpMuted, fontSize: 12)),
                ])),
              ]))),
              const SizedBox(height: 16),
              const SectionHeading('قائمة اللاعبين'),
              if (players.isEmpty)
                const Text('قائمة اللاعبين غير متاحة من المصدر حالياً.', style: TextStyle(color: mpMuted))
              else
                Card(child: Column(children: players.map((raw) {
                  final p = Map<String, dynamic>.from(raw);
                  return ListTile(
                    dense: true,
                    leading: CircleAvatar(radius: 16, backgroundColor: Colors.white.withValues(alpha: .07), child: Text('${p['number'] ?? '—'}', style: const TextStyle(fontSize: 11))),
                    title: Text('${p['name'] ?? 'لاعب'}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    subtitle: Text('${p['position'] ?? p['pos'] ?? ''}', style: const TextStyle(fontSize: 10, color: mpMuted)),
                  );
                }).toList())),
              const SizedBox(height: 16),
              const SectionHeading('آخر النتائج'),
              if (recent.isEmpty)
                const Text('لا تتوفر نتائج سابقة من المصدر.', style: TextStyle(color: mpMuted))
              else
                ...recent.map((m) => Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: MatchCard(match: m, onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => MatchDetailsScreen(matchId: m.id)))),
                )),
              const SizedBox(height: 16),
              const SectionHeading('الترتيب'),
              const Text('لا يوجد ترتيب دوري مرتبط بهذا المنتخب ضمن البيانات المستلمة.', style: TextStyle(color: mpMuted)),
            ]);
          },
        ),
      );
}
