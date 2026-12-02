import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_models.dart';
import '../services/api_service.dart';
import '../widgets/common.dart';

class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key});
  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  late Future<List<NewsItem>> _future;
  @override
  void initState() { super.initState(); _future = ApiService.instance.news(); }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<NewsItem>>(
        future: _future,
        builder: (context, snapshot) {
          final items = snapshot.data ?? [];
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text('الأخبار الرسمية', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            const Text('أخبار منتخبات المغرب من المصادر الرسمية التي يضبطها الخادم فقط.', style: TextStyle(color: mpMuted)),
            const SizedBox(height: 16),
            if (snapshot.connectionState == ConnectionState.waiting) const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (snapshot.hasError) EmptyState(title: 'الأخبار غير متاحة', message: '${snapshot.error}', onRetry: () => setState(() => _future = ApiService.instance.news()), icon: Icons.article_outlined)
            else if (items.isEmpty) const EmptyState(title: 'لا توجد أخبار موثقة حالياً', message: 'أضف خلاصات RSS الرسمية المعتمدة في إعداد الخادم لتظهر الأخبار هنا.', icon: Icons.verified_outlined)
            else ...items.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: item.url.isEmpty ? null : () async {
                  final uri = Uri.tryParse(item.url);
                  if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
                child: Padding(padding: const EdgeInsets.all(15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (item.image.isNotEmpty)
                    ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(item.image, height: 170, width: double.infinity, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink())),
                  if (item.image.isNotEmpty) const SizedBox(height: 12),
                  Text(item.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  if (item.summary.isNotEmpty) ...[
                    const SizedBox(height: 7),
                    Text(item.summary, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: mpMuted)),
                  ],
                  const SizedBox(height: 10),
                  const Row(children: [Icon(Icons.open_in_new, size: 14, color: mpGreen), SizedBox(width: 6), Text('المصدر الرسمي', style: TextStyle(color: mpGreen, fontSize: 11, fontWeight: FontWeight.w700))]),
                ])),
              )),
            )),
          ]);
        },
      );
}
