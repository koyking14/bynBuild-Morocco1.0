import 'dart:convert';

import 'package:http/http.dart' as http;

import '../app_config.dart';
import '../models/app_models.dart';

class ApiException implements Exception {
  const ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();
  final http.Client _client = http.Client();

  Uri _uri(String path, [Map<String, String>? query]) {
    if (!AppConfig.apiConfigured) {
      throw const ApiException('الخادم غير مربوط بعد. أضف API_BASE_URL بعد نشر الخادم.');
    }
    final base = AppConfig.apiBaseUrl.replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$base$path').replace(queryParameters: query);
  }

  Future<dynamic> _get(String path, [Map<String, String>? query]) async {
    try {
      final response = await _client
          .get(_uri(path, query), headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 15));
      final body = response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final message = body is Map ? '${body['error'] ?? 'تعذر جلب البيانات'}' : 'خطأ ${response.statusCode}';
        throw ApiException(message);
      }
      return body;
    } on ApiException {
      rethrow;
    } on http.ClientException {
      throw const ApiException('تعذر الاتصال بالخادم. تحقق من اتصال الإنترنت.');
    } on FormatException {
      throw const ApiException('استجابة الخادم غير صالحة.');
    } catch (_) {
      throw const ApiException('حدث خطأ أثناء تحميل البيانات. حاول مجدداً.');
    }
  }

  Future<List<MatchItem>> matches({required DateTime date, String? categoryCode, bool liveOnly = false}) async {
    final day = '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final query = <String, String>{'date': day};
    if (categoryCode != null && categoryCode.isNotEmpty) query['category'] = categoryCode;
    if (liveOnly) query['live'] = 'true';
    final result = await _get('/v1/matches', query);
    final items = result is Map ? result['items'] : result;
    if (items is! List) return const [];
    return items.whereType<Map>().map((e) => MatchItem.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<List<MatchItem>> liveMatches({String? categoryCode}) async {
    final query = <String, String>{'live': 'true'};
    if (categoryCode != null && categoryCode.isNotEmpty) query['category'] = categoryCode;
    final result = await _get('/v1/matches', query);
    final items = result is Map ? result['items'] : result;
    if (items is! List) return const [];
    return items.whereType<Map>().map((e) => MatchItem.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<MatchItem> matchDetails(int id) async {
    final result = await _get('/v1/matches/$id');
    final item = result is Map ? (result['item'] ?? result) : result;
    if (item is! Map) throw const ApiException('تفاصيل المباراة غير متاحة.');
    return MatchItem.fromJson(Map<String, dynamic>.from(item));
  }

  Future<List<TeamCategory>> categories() async {
    try {
      final result = await _get('/v1/categories');
      final items = result is Map ? result['items'] : result;
      if (items is List) {
        final parsed = items.whereType<Map>()
            .map((e) => TeamCategory.fromJson(Map<String, dynamic>.from(e)))
            .where((e) => e.code.isNotEmpty && e.title.isNotEmpty)
            .toList();
        if (parsed.isNotEmpty) return parsed;
      }
    } catch (_) {}
    return TeamCategory.all;
  }

  Future<List<TeamItem>> teams() async {
    final result = await _get('/v1/teams');
    final items = result is Map ? result['items'] : result;
    if (items is! List) return const [];
    return items.whereType<Map>().map((e) => TeamItem.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<Map<String, dynamic>> teamDetails(int id) async {
    final result = await _get('/v1/teams/$id');
    if (result is! Map) throw const ApiException('بيانات المنتخب غير متاحة.');
    return Map<String, dynamic>.from(result);
  }

  Future<List<NewsItem>> news() async {
    final result = await _get('/v1/news');
    final items = result is Map ? result['items'] : result;
    if (items is! List) return const [];
    return items.whereType<Map>().map((e) => NewsItem.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<void> registerDevice({
    required String deviceId,
    String? fcmToken,
    required List<String> categories,
    required List<String> eventTypes,
    required bool sound,
    required bool vibration,
    required bool enabled,
    required List<int> reminderMatchIds,
  }) async {
    if (!AppConfig.apiConfigured) return;
    final uri = _uri('/v1/devices/register');
    final response = await _client
        .post(uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'deviceId': deviceId,
              'fcmToken': fcmToken,
              'categories': categories,
              'eventTypes': eventTypes,
              'sound': sound,
              'vibration': vibration,
              'enabled': enabled,
              'reminderMatchIds': reminderMatchIds,
            }))
        .timeout(const Duration(seconds: 12));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const ApiException('تعذر حفظ إعدادات الإشعارات على الخادم.');
    }
  }
}
