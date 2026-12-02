import 'dart:async';

import 'package:flutter/material.dart';

import '../app_config.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import '../services/app_storage.dart';
import '../services/notification_service.dart';
import '../widgets/common.dart';

class MatchDetailsScreen extends StatefulWidget {
  const MatchDetailsScreen({super.key, required this.matchId});
  final int matchId;

  @override
  State<MatchDetailsScreen> createState() => _MatchDetailsScreenState();
}

class _MatchDetailsScreenState extends State<MatchDetailsScreen> with SingleTickerProviderStateMixin {
  late Future<MatchItem> _future;
  late final TabController _tabs;
  bool _favorite = false;
  bool _reminderEnabled = false;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _future = ApiService.instance.matchDetails(widget.matchId);
    _refreshTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) setState(() => _future = ApiService.instance.matchDetails(widget.matchId));
    });
    _tabs = TabController(length: 4, vsync: this);
    AppStorage.favoriteMatches().then((ids) { if (mounted) setState(() => _favorite = ids.contains(widget.matchId)); });
    AppStorage.reminderMatches().then((ids) { if (mounted) setState(() => _reminderEnabled = ids.contains(widget.matchId)); });
  }

  @override
  void dispose() { _refreshTimer?.cancel(); _tabs.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('تفاصيل المباراة'),
          actions: [
            IconButton(
              onPressed: () async {
                await AppStorage.toggleFavoriteMatch(widget.matchId);
                setState(() => _favorite = !_favorite);
              },
              icon: Icon(_favorite ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: _favorite ? const Color(0xFFFFC857) : Colors.white),
            ),
          ],
        ),
        body: FutureBuilder<MatchItem>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasError && !snapshot.hasData) return EmptyState(title: 'تعذر تحميل تفاصيل المباراة', message: '${snapshot.error}', onRetry: () => setState(() => _future = ApiService.instance.matchDetails(widget.matchId)));
            if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return EmptyState(title: 'تعذر تحديث التفاصيل', message: '${snapshot.error}', onRetry: () => setState(() => _future = ApiService.instance.matchDetails(widget.matchId)));
            final match = snapshot.data!;
            return Column(children: [
              _scoreHeader(match),
              Material(
                color: const Color(0xFF111923),
                child: TabBar(
                  controller: _tabs,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  indicatorColor: mpRed,
                  labelColor: Colors.white,
                  unselectedLabelColor: mpMuted,
                  tabs: const [Tab(text: 'نظرة عامة'), Tab(text: 'التشكيلة'), Tab(text: 'الإحصائيات'), Tab(text: 'الأحداث')],
                ),
              ),
              Expanded(child: TabBarView(controller: _tabs, children: [
                _overview(match),
                _lineups(match),
                _statistics(match),
                _events(match),
              ])),
            ]);
          },
        ),
      );

  Widget _scoreHeader(MatchItem match) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF541727), Color(0xFF1A242E)], begin: Alignment.topRight, end: Alignment.bottomLeft)),
        child: Column(children: [
          Text(match.competition.isEmpty ? 'بطولة غير متاحة' : match.competition, style: const TextStyle(color: Color(0xFFD8C6CC), fontSize: 12, fontWeight: FontWeight.w600)),
          if (match.round.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(match.round, style: const TextStyle(color: mpMuted, fontSize: 10))),
          const SizedBox(height: 15),
          Row(children: [
            Expanded(child: _teamHeader(match.homeName, match.homeLogo)),
            Column(children: [
              Text(match.score, style: const TextStyle(fontSize: 31, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              if (match.isLive)
                Text(match.elapsed == null ? 'مباشر' : "${match.elapsed}'", style: const TextStyle(color: Color(0xFFFF7A88), fontWeight: FontWeight.w800))
              else Text(match.status.isEmpty ? match.dateLabel : match.status, style: const TextStyle(color: Color(0xFFE0C7CF), fontSize: 10)),
            ]),
            Expanded(child: _teamHeader(match.awayName, match.awayLogo)),
          ]),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.calendar_today_outlined, size: 13, color: Color(0xFFD2C2C8)),
            const SizedBox(width: 6),
            Text(match.dateLabel, style: const TextStyle(color: Color(0xFFD2C2C8), fontSize: 11)),
            if (match.venue.isNotEmpty) ...[
              const SizedBox(width: 14),
              const Icon(Icons.stadium_outlined, size: 14, color: Color(0xFFD2C2C8)),
              const SizedBox(width: 5),
              Flexible(child: Text(match.venue, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFD2C2C8), fontSize: 11))),
            ],
          ]),
        ]),
      );

  Widget _teamHeader(String name, String logo) => Column(children: [
        TeamBadge(name: name, logo: logo, size: 52),
        const SizedBox(height: 8),
        Text(name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
      ]);

  Widget _overview(MatchItem m) => ListView(padding: const EdgeInsets.all(15), children: [
        _reminderCard(m),
        const SizedBox(height: 14),
        const SectionHeading('معلومات المباراة'),
        _infoCard([
          _infoRow('البطولة', m.competition),
          _infoRow('الجولة', m.round),
          _infoRow('الملعب', m.venue),
          _infoRow('المدينة', m.city),
          _infoRow('الحكم', m.referee),
          _infoRow('الطقس', m.weather),
          _infoRow('مصدر البيانات', m.source),
        ]),
        const SizedBox(height: 16),
        const SectionHeading('القنوات الناقلة'),
        if (m.broadcasts.isEmpty)
          _emptyInfo('لا توجد معلومات بث رسمية متاحة لهذه المباراة.')
        else
          ...m.broadcasts.map((b) => _broadcastCard(b)),
        const SizedBox(height: 16),
        const SectionHeading('المواجهات السابقة'),
        if (m.h2h.isEmpty)
          _emptyInfo('سجل المواجهات المباشرة غير متاح من المصدر المرتبط.')
        else
          ...m.h2h.map((item) => _infoCard([
            _infoRow('المباراة', '${item['home'] ?? ''} — ${item['away'] ?? ''}'),
            _infoRow('النتيجة', '${item['score'] ?? '—'}'),
            _infoRow('التاريخ', '${item['date'] ?? ''}'),
          ])),
        const SizedBox(height: 16),
        const SectionHeading('الفيديو الرسمي'),
        if (m.highlights.isEmpty) _emptyInfo('لا يتوفر رابط ملخص رسمي ضمن البيانات المستلمة.')
        else ...m.highlights.map((v) => _infoCard([_infoRow('${v['title'] ?? 'ملخص المباراة'}', '${v['url'] ?? ''}') ])),
      ]);

  Widget _lineups(MatchItem m) {
    if (m.lineups.isEmpty) return const EmptyState(title: 'التشكيلات لم تُعلن بعد', message: 'ستظهر التشكيلة الرسمية والبدلاء والمدرب عندما تصل من مزوّد البيانات.', icon: Icons.groups_outlined);
    return ListView(padding: const EdgeInsets.all(15), children: [
      if (m.homeFormation.isNotEmpty || m.awayFormation.isNotEmpty)
        Card(child: Padding(padding: const EdgeInsets.all(13), child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _formationInfo(m.homeName, m.homeFormation),
          const Text('التشكيل', style: TextStyle(color: mpMuted, fontSize: 11)),
          _formationInfo(m.awayName, m.awayFormation),
        ]))),
      const SizedBox(height: 12),
      ...m.lineups.map((entry) {
        final team = _map(entry['team']);
        final start = _mapList(entry['startXI']);
        final subs = _mapList(entry['substitutes']);
        final coach = _map(entry['coach']);
        return Padding(
          padding: const EdgeInsets.only(bottom: 13),
          child: Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${team['name'] ?? 'المنتخب'}', style: const TextStyle(fontWeight: FontWeight.w900)),
            const SizedBox(height: 5),
            if ('${entry['formation'] ?? ''}'.isNotEmpty) Text('الخطة: ${entry['formation']}', style: const TextStyle(color: mpMuted, fontSize: 11)),
            if ('${coach['name'] ?? ''}'.isNotEmpty) Text('المدرب: ${coach['name']}', style: const TextStyle(color: mpMuted, fontSize: 11)),
            const SizedBox(height: 10),
            _pitchBoard(start, reverse: '${team['name'] ?? ''}' == m.awayName),
            const SizedBox(height: 12),
            const Text('التشكيلة الأساسية', style: TextStyle(color: mpGreen, fontWeight: FontWeight.w800, fontSize: 12)),
            ...start.map(_playerRow),
            if (subs.isNotEmpty) ...[
              const Divider(height: 22),
              const Text('البدلاء', style: TextStyle(color: mpMuted, fontWeight: FontWeight.w800, fontSize: 12)),
              ...subs.map(_playerRow),
            ],
          ]))),
        );
      }),
      _emptyInfo('ملاحظة: لا يمكن استنتاج الغيابات أو الإصابة من غياب اللاعب عن التشكيلة؛ تظهر فقط عندما يوردها مصدر موثوق.'),
    ]);
  }

  Widget _statistics(MatchItem m) {
    if (m.statistics.isEmpty) return const EmptyState(title: 'الإحصائيات غير متاحة', message: 'سيتم عرض الاستحواذ والتسديدات والتمريرات والركنيات عندما يوفرها المصدر للمباراة.', icon: Icons.analytics_outlined);
    final home = m.statistics.isNotEmpty ? _map(m.statistics[0]) : <String, dynamic>{};
    final away = m.statistics.length > 1 ? _map(m.statistics[1]) : <String, dynamic>{};
    final a = _mapList(home['statistics']);
    final b = _mapList(away['statistics']);
    final right = {for (final item in b) '${item['type']}': item['value']};
    return ListView(padding: const EdgeInsets.all(15), children: [
      Card(child: Padding(padding: const EdgeInsets.all(15), child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('${_map(home['team'])['name'] ?? m.homeName}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11)), Text('${_map(away['team'])['name'] ?? m.awayName}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11))]),
        const SizedBox(height: 14),
        ...a.map((item) => _statRow('${item['type'] ?? ''}', '${item['value'] ?? '—'}', '${right['${item['type']}'] ?? '—'}')),
      ]))),
    ]);
  }

  Widget _events(MatchItem m) {
    if (m.events.isEmpty) return const EmptyState(title: 'لا توجد أحداث مسجلة', message: 'ستظهر الأهداف والتبديلات والبطاقات مع الدقيقة واللاعب عند وصولها من المصدر.', icon: Icons.timeline_rounded);
    return ListView(padding: const EdgeInsets.all(15), children: [
      const SectionHeading('تسلسل أحداث المباراة'),
      ...m.events.map((e) {
        final time = _map(e['time']);
        final player = _map(e['player']);
        final assist = _map(e['assist']);
        final text = [e['type'], e['detail']].where((x) => x != null && '$x'.isNotEmpty).join(' • ');
        return Card(
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), child: Row(children: [
            Container(width: 46, alignment: Alignment.center, child: Text("${time['elapsed'] ?? '—'}'", style: const TextStyle(color: mpRed, fontWeight: FontWeight.w900))),
            const SizedBox(width: 10),
            const Icon(Icons.sports_soccer_outlined, size: 19, color: mpMuted),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${player['name'] ?? 'حدث المباراة'}', style: const TextStyle(fontWeight: FontWeight.w800)),
              Text(text, style: const TextStyle(color: mpMuted, fontSize: 11)),
              if ('${assist['name'] ?? ''}'.isNotEmpty) Text('صناعة: ${assist['name']}', style: const TextStyle(color: mpMuted, fontSize: 10)),
            ])),
          ])),
        );
      }),
    ]);
  }

  Widget _reminderCard(MatchItem match) {
    final canRemind = match.kickoff != null && match.kickoff!.isAfter(DateTime.now());
    return Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
      Container(width: 40, height: 40, decoration: BoxDecoration(color: mpGreen.withValues(alpha: .14), borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.notifications_active_outlined, color: mpGreen)),
      const SizedBox(width: 11),
      const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('تذكير بالمباراة', style: TextStyle(fontWeight: FontWeight.w800)),
        SizedBox(height: 3),
        Text('قبل 24 ساعة وساعة و15 دقيقة', style: TextStyle(color: mpMuted, fontSize: 10)),
      ])),
      FilledButton.tonal(
        onPressed: !canRemind ? null : () async {
          await AppStorage.toggleMatchReminder(match.id);
          await NotificationService.instance.syncDevice();
          if (!mounted) return;
          setState(() => _reminderEnabled = !_reminderEnabled);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
            !AppConfig.apiConfigured || !AppConfig.pushConfigured
                ? 'تم حفظ الاختيار على الجهاز. اربط الخادم ومزوّد الإشعارات لتفعيل التذكير.'
                : (_reminderEnabled ? 'تم تفعيل تذكير المباراة.' : 'تم إلغاء تذكير المباراة.'),
          )));
        },
        child: Text(_reminderEnabled ? 'مفعّل' : 'أضف تذكيراً'),
      ),
    ])));
  }

  Widget _pitchBoard(List<Map<String, dynamic>> players, {required bool reverse}) {
    final positioned = <({Map<String, dynamic> row, int line, int lane})>[];
    for (final row in players) {
      final player = _map(row['player']);
      final grid = '${player['grid'] ?? ''}';
      final parts = grid.split(':');
      if (parts.length != 2) continue;
      final line = int.tryParse(parts[0]);
      final lane = int.tryParse(parts[1]);
      if (line != null && lane != null && line > 0 && lane > 0) {
        positioned.add((row: row, line: line, lane: lane));
      }
    }
    if (positioned.isEmpty) {
      return Container(
        height: 58,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: mpGreen.withValues(alpha: .10), borderRadius: BorderRadius.circular(12)),
        child: const Text('الرسم التكتيكي غير متاح من بيانات التشكيلة.', style: TextStyle(color: mpMuted, fontSize: 10)),
      );
    }
    final maxLine = positioned.map((e) => e.line).reduce((a, b) => a > b ? a : b);
    final maxLane = positioned.map((e) => e.lane).reduce((a, b) => a > b ? a : b);
    return Container(
      height: 310,
      decoration: BoxDecoration(color: const Color(0xFF145638), borderRadius: BorderRadius.circular(13)),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(builder: (context, constraints) => Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _PitchPainter())),
        for (final entry in positioned)
          Positioned(
            left: (entry.lane / (maxLane + 1)) * constraints.maxWidth - 17,
            top: (reverse ? 1 - entry.line / (maxLine + 1) : entry.line / (maxLine + 1)) * constraints.maxHeight - 17,
            child: GestureDetector(
              onTap: () {
                final player = _map(entry.row['player']);
                showModalBottomSheet<void>(context: context, backgroundColor: mpCard, builder: (_) => SafeArea(child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${player['name'] ?? 'لاعب'}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                    const SizedBox(height: 8),
                    Text('الرقم: ${player['number'] ?? 'غير متاح'}', style: const TextStyle(color: mpMuted)),
                    Text('المركز: ${player['pos'] ?? 'غير متاح'}', style: const TextStyle(color: mpMuted)),
                  ]),
                )));
              },
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: mpRed, width: 2)),
                  child: Text('${_map(entry.row['player'])['number'] ?? '•'}', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900, fontSize: 10)),
                ),
                Container(
                  constraints: const BoxConstraints(maxWidth: 76),
                  padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                  decoration: BoxDecoration(color: Colors.black.withValues(alpha: .42), borderRadius: BorderRadius.circular(4)),
                  child: Text('${_map(entry.row['player'])['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
          ),
      ])),
    );
  }

  Widget _broadcastCard(Map<String, dynamic> b) => Card(child: Padding(padding: const EdgeInsets.all(13), child: Column(children: [
        _infoRow('القناة', '${b['channel'] ?? 'غير محدد'}'),
        _infoRow('القمر', '${b['satellite'] ?? ''}'),
        _infoRow('التردد', '${b['frequency'] ?? ''}'),
        _infoRow('المعلق', '${b['commentator'] ?? ''}'),
        if ('${b['time'] ?? ''}'.isNotEmpty) _infoRow('وقت البث', '${b['time']}'),
      ])));

  Widget _infoCard(List<Widget> rows) => Card(child: Padding(padding: const EdgeInsets.all(13), child: Column(children: rows)));
  Widget _infoRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          SizedBox(width: 94, child: Text(label, style: const TextStyle(color: mpMuted, fontSize: 11))),
          Expanded(child: Text(value.isEmpty ? 'غير متاح' : value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12))),
        ]),
      );
  Widget _emptyInfo(String text) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: mpCard, borderRadius: BorderRadius.circular(14)), child: Text(text, style: const TextStyle(color: mpMuted, fontSize: 12)));
  Widget _formationInfo(String team, String formation) => Column(children: [Text(team, style: const TextStyle(color: mpMuted, fontSize: 10)), Text(formation.isEmpty ? '—' : formation, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))]);
  Widget _playerRow(Map<String, dynamic> row) {
    final p = _map(row['player']);
    return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [
      SizedBox(width: 28, child: Text('${p['number'] ?? '—'}', style: const TextStyle(color: mpGreen, fontWeight: FontWeight.w900))),
      Expanded(child: Text('${p['name'] ?? 'لاعب'}', style: const TextStyle(fontSize: 12))),
      Text('${p['pos'] ?? ''}', style: const TextStyle(color: mpMuted, fontSize: 10)),
    ]));
  }
  Widget _statRow(String label, String homeValue, String awayValue) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(children: [
          Row(children: [Expanded(child: Text(homeValue, style: const TextStyle(fontWeight: FontWeight.w800))), Text(label, style: const TextStyle(color: mpMuted, fontSize: 11)), Expanded(child: Text(awayValue, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w800)))]),
          const SizedBox(height: 7),
          Row(children: [Expanded(child: Container(height: 4, decoration: BoxDecoration(color: mpGreen, borderRadius: BorderRadius.circular(5)))), const SizedBox(width: 4), Expanded(child: Container(height: 4, decoration: BoxDecoration(color: mpRed, borderRadius: BorderRadius.circular(5))))]),
        ]),
      );
}

class _PitchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: .52)..style = PaintingStyle.stroke..strokeWidth = 1.2;
    final bounds = Rect.fromLTWH(9, 9, size.width - 18, size.height - 18);
    canvas.drawRect(bounds, paint);
    canvas.drawLine(Offset(9, size.height / 2), Offset(size.width - 9, size.height / 2), paint);
    canvas.drawCircle(Offset(size.width / 2, size.height / 2), 35, paint);
    canvas.drawRect(Rect.fromLTWH(size.width * .25, 9, size.width * .5, 48), paint);
    canvas.drawRect(Rect.fromLTWH(size.width * .25, size.height - 57, size.width * .5, 48), paint);
    canvas.drawRect(Rect.fromLTWH(size.width * .39, 9, size.width * .22, 17), paint);
    canvas.drawRect(Rect.fromLTWH(size.width * .39, size.height - 26, size.width * .22, 17), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Map<String, dynamic> _map(dynamic value) => value is Map<String, dynamic> ? value : <String, dynamic>{};
List<Map<String, dynamic>> _mapList(dynamic value) => value is List
    ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <Map<String, dynamic>>[];
