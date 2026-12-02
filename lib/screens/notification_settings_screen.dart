import 'package:flutter/material.dart';

import '../models/app_models.dart';
import '../services/api_service.dart';
import '../services/app_storage.dart';
import '../services/notification_service.dart';
import '../widgets/common.dart';

const _eventLabels = <String, String>{
  'match_start': 'بداية المباراة',
  'goal': 'هدف',
  'goal_cancelled': 'إلغاء هدف',
  'penalty': 'ضربة جزاء',
  'red_card': 'بطاقة حمراء',
  'half_time': 'نهاية الشوط',
  'full_time': 'نهاية المباراة',
  'lineup': 'التشكيلة الرسمية',
  'breaking_news': 'خبر عاجل',
  'reminder_24h': 'تذكير قبل 24 ساعة',
  'reminder_1h': 'تذكير قبل ساعة',
  'reminder_15m': 'تذكير قبل 15 دقيقة',
};

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});
  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  bool _ready = false;
  bool _enabled = true;
  bool _sound = true;
  bool _vibration = true;
  List<String> _categories = [];
  List<TeamCategory> _availableCategories = TeamCategory.all;
  List<String> _events = [];

  @override
  void initState() {
    super.initState();
    _load();
    ApiService.instance.categories().then((items) { if (mounted) setState(() => _availableCategories = items); });
  }
  Future<void> _load() async {
    final values = await Future.wait([AppStorage.categories(), AppStorage.events(), AppStorage.enabled(), AppStorage.sound(), AppStorage.vibration()]);
    if (!mounted) return;
    setState(() {
      _categories = values[0] as List<String>;
      _events = values[1] as List<String>;
      _enabled = values[2] as bool;
      _sound = values[3] as bool;
      _vibration = values[4] as bool;
      _ready = true;
    });
  }

  Future<void> _save() async {
    await AppStorage.saveNotificationSettings(categories: _categories, events: _events, sound: _sound, vibration: _vibration, enabled: _enabled);
    await NotificationService.instance.syncDevice();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(title: const Text('إعدادات التنبيهات')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: SwitchListTile(
          value: _enabled,
          onChanged: (v) async { setState(() => _enabled = v); await _save(); },
          activeThumbColor: mpGreen,
          title: const Text('تفعيل إشعارات التطبيق', style: TextStyle(fontWeight: FontWeight.w800)),
          subtitle: const Text('استقبال تحديثات المباريات والأخبار على هذا الجهاز.', style: TextStyle(color: mpMuted)),
        )),
        const SizedBox(height: 15),
        const SectionHeading('الفئات التي تتابعها'),
        Card(child: Column(children: _availableCategories.map((category) => CheckboxListTile(
          value: _categories.contains(category.code),
          activeColor: mpRed,
          title: Text(category.title),
          subtitle: Text(category.subtitle, style: const TextStyle(color: mpMuted, fontSize: 11)),
          onChanged: (v) async {
            setState(() => v == true ? _categories.add(category.code) : _categories.remove(category.code));
            await _save();
          },
        )).toList())),
        const SizedBox(height: 15),
        const SectionHeading('أنواع التنبيهات'),
        Card(child: Column(children: _eventLabels.entries.map((entry) => CheckboxListTile(
          value: _events.contains(entry.key),
          activeColor: mpRed,
          title: Text(entry.value),
          onChanged: (v) async {
            setState(() => v == true ? _events.add(entry.key) : _events.remove(entry.key));
            await _save();
          },
        )).toList())),
        const SizedBox(height: 15),
        const SectionHeading('طريقة التنبيه'),
        Card(child: Column(children: [
          SwitchListTile(value: _sound, activeThumbColor: mpGreen, title: const Text('الصوت'), onChanged: (v) async { setState(() => _sound = v); await _save(); }),
          SwitchListTile(value: _vibration, activeThumbColor: mpGreen, title: const Text('الاهتزاز'), onChanged: (v) async { setState(() => _vibration = v); await _save(); }),
        ])),
        const SizedBox(height: 16),
        const Text('تعمل الإشعارات الفورية بعد ربط Firebase والخادم ومزوّد الإشعارات. سرعة وصولها تعتمد على المصدر والشبكة ونظام الهاتف.', style: TextStyle(color: mpMuted, fontSize: 11, height: 1.5)),
      ]),
    );
  }
}
