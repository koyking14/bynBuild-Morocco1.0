import 'package:intl/intl.dart';

class TeamCategory {
  const TeamCategory(this.code, this.title, this.subtitle);
  final String code;
  final String title;
  final String subtitle;

  factory TeamCategory.fromJson(Map<String, dynamic> json) => TeamCategory(
        '${json['code'] ?? ''}',
        '${json['name'] ?? json['code'] ?? ''}',
        '${json['subtitle'] ?? ''}',
      );

  static const all = <TeamCategory>[
    TeamCategory('senior_men', 'المنتخب الأول رجال', 'المنتخب الوطني الأول'),
    TeamCategory('senior_women', 'المنتخب الأول سيدات', 'المنتخب الوطني للسيدات'),
    TeamCategory('u23', 'المنتخب الأولمبي U23', 'الأقل من 23 سنة'),
    TeamCategory('u20_men', 'منتخب U20 رجال', 'الأقل من 20 سنة'),
    TeamCategory('u20_women', 'منتخب U20 سيدات', 'الأقل من 20 سنة'),
    TeamCategory('u17_men', 'منتخب U17 رجال', 'الأقل من 17 سنة'),
    TeamCategory('u17_women', 'منتخب U17 سيدات', 'الأقل من 17 سنة'),
    TeamCategory('u15', 'منتخب U15', 'الأقل من 15 سنة'),
    TeamCategory('futsal_men', 'الفوتسال رجال', 'كرة القدم داخل القاعة'),
    TeamCategory('futsal_women', 'الفوتسال سيدات', 'كرة القدم داخل القاعة'),
    TeamCategory('beach_men', 'الكرة الشاطئية رجال', 'Beach Soccer'),
    TeamCategory('beach_women', 'الكرة الشاطئية سيدات', 'Beach Soccer'),
  ];
}

class TeamItem {
  const TeamItem({
    required this.id,
    required this.code,
    required this.name,
    required this.categoryCode,
    this.logo = '',
    this.coach = '',
    this.country = 'المغرب',
  });

  final int id;
  final String code;
  final String name;
  final String categoryCode;
  final String logo;
  final String coach;
  final String country;

  factory TeamItem.fromJson(Map<String, dynamic> json) => TeamItem(
        id: _asInt(json['id']),
        code: '${json['code'] ?? ''}',
        name: '${json['name'] ?? 'اسم المنتخب غير متاح'}',
        categoryCode: '${json['categoryCode'] ?? json['category_code'] ?? ''}',
        logo: '${json['logo'] ?? ''}',
        coach: '${json['coach'] ?? ''}',
        country: '${json['country'] ?? 'المغرب'}',
      );
}

class MatchItem {
  const MatchItem({
    required this.id,
    required this.homeName,
    required this.awayName,
    required this.categoryCode,
    this.homeLogo = '',
    this.awayLogo = '',
    this.homeScore,
    this.awayScore,
    this.status = '',
    this.statusShort = '',
    this.elapsed,
    this.kickoff,
    this.venue = '',
    this.city = '',
    this.referee = '',
    this.competition = '',
    this.round = '',
    this.homeFormation = '',
    this.awayFormation = '',
    this.lineups = const [],
    this.events = const [],
    this.statistics = const [],
    this.broadcasts = const [],
    this.commentary = const [],
    this.source = '',
    this.weather = '',
    this.h2h = const [],
    this.highlights = const [],
  });

  final int id;
  final String homeName;
  final String awayName;
  final String categoryCode;
  final String homeLogo;
  final String awayLogo;
  final int? homeScore;
  final int? awayScore;
  final String status;
  final String statusShort;
  final int? elapsed;
  final DateTime? kickoff;
  final String venue;
  final String city;
  final String referee;
  final String competition;
  final String round;
  final String homeFormation;
  final String awayFormation;
  final List<Map<String, dynamic>> lineups;
  final List<Map<String, dynamic>> events;
  final List<Map<String, dynamic>> statistics;
  final List<Map<String, dynamic>> broadcasts;
  final List<String> commentary;
  final String source;
  final String weather;
  final List<Map<String, dynamic>> h2h;
  final List<Map<String, dynamic>> highlights;

  bool get isLive => const {'1H', 'HT', '2H', 'ET', 'P', 'LIVE', 'BT'}.contains(statusShort);
  bool get hasScore => homeScore != null && awayScore != null;
  String get score => hasScore ? '$homeScore - $awayScore' : '—';
  String get dateLabel => kickoff == null ? 'موعد غير محدد' : DateFormat('dd/MM • HH:mm').format(kickoff!.toLocal());

  factory MatchItem.fromJson(Map<String, dynamic> json) {
    final fixture = _asMap(json['fixture']);
    final teams = _asMap(json['teams']);
    final home = _asMap(teams['home']);
    final away = _asMap(teams['away']);
    final goals = _asMap(json['goals']);
    final status = _asMap(_asMap(fixture['status']));
    final venue = _asMap(fixture['venue']);
    final league = _asMap(json['league']);
    final detail = _asMap(json['detail']);
    final rawLineups = _asList(detail['lineups'] ?? json['lineups']);
    final broadcasts = _asList(detail['broadcasts'] ?? json['broadcasts']);
    return MatchItem(
      id: _asInt(fixture['id'] ?? json['id']),
      homeName: '${home['name'] ?? json['homeName'] ?? 'غير متاح'}',
      awayName: '${away['name'] ?? json['awayName'] ?? 'غير متاح'}',
      categoryCode: '${json['categoryCode'] ?? json['category_code'] ?? ''}',
      homeLogo: '${home['logo'] ?? ''}',
      awayLogo: '${away['logo'] ?? ''}',
      homeScore: _nullableInt(goals['home'] ?? json['homeScore']),
      awayScore: _nullableInt(goals['away'] ?? json['awayScore']),
      status: '${status['long'] ?? json['status'] ?? ''}',
      statusShort: '${status['short'] ?? json['statusShort'] ?? ''}',
      elapsed: _nullableInt(status['elapsed'] ?? json['elapsed']),
      kickoff: DateTime.tryParse('${fixture['date'] ?? json['kickoff'] ?? ''}'),
      venue: '${venue['name'] ?? json['venue'] ?? ''}',
      city: '${venue['city'] ?? json['city'] ?? ''}',
      referee: '${fixture['referee'] ?? json['referee'] ?? ''}',
      competition: '${league['name'] ?? json['competition'] ?? ''}',
      round: '${league['round'] ?? json['round'] ?? ''}',
      homeFormation: _formation(rawLineups, 0),
      awayFormation: _formation(rawLineups, 1),
      lineups: rawLineups,
      events: _asList(detail['events'] ?? json['events']),
      statistics: _asList(detail['statistics'] ?? json['statistics']),
      broadcasts: broadcasts,
      commentary: (detail['commentary'] is List)
          ? (detail['commentary'] as List).map((e) => '$e').toList()
          : const [],
      source: '${json['source'] ?? 'API-Football'}',
      weather: '${detail['weather'] ?? json['weather'] ?? ''}',
      h2h: _asList(detail['h2h'] ?? json['h2h']),
      highlights: _asList(detail['highlights'] ?? json['highlights']),
    );
  }

  static String _formation(List<Map<String, dynamic>> items, int index) {
    if (items.length <= index) return '';
    return '${items[index]['formation'] ?? ''}';
  }
}

class NewsItem {
  const NewsItem({required this.title, required this.url, this.summary = '', this.image = '', this.publishedAt});
  final String title;
  final String url;
  final String summary;
  final String image;
  final DateTime? publishedAt;

  factory NewsItem.fromJson(Map<String, dynamic> json) => NewsItem(
        title: '${json['title'] ?? ''}',
        url: '${json['url'] ?? ''}',
        summary: '${json['summary'] ?? ''}',
        image: '${json['image'] ?? ''}',
        publishedAt: DateTime.tryParse('${json['publishedAt'] ?? ''}'),
      );
}

Map<String, dynamic> _asMap(dynamic value) => value is Map<String, dynamic> ? value : <String, dynamic>{};
List<Map<String, dynamic>> _asList(dynamic value) => value is List
    ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <Map<String, dynamic>>[];
int _asInt(dynamic value) => value is int ? value : int.tryParse('$value') ?? 0;
int? _nullableInt(dynamic value) => value == null ? null : (value is int ? value : int.tryParse('$value'));
