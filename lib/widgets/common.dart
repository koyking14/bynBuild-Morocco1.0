import 'package:flutter/material.dart';

import '../models/app_models.dart';

const Color mpRed = Color(0xFFC8102E);
const Color mpGreen = Color(0xFF16865B);
const Color mpCard = Color(0xFF151D27);
const Color mpMuted = Color(0xFF8E9AA9);

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {super.key, this.action, this.onTap});
  final String title;
  final String? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
          if (action != null)
            TextButton(onPressed: onTap, child: Text(action!, style: const TextStyle(color: mpRed))),
        ],
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, required this.message, this.icon = Icons.sports_soccer_outlined, this.onRetry});
  final String title;
  final String message;
  final IconData icon;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 42),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .05), borderRadius: BorderRadius.circular(24)),
              child: Icon(icon, size: 34, color: mpMuted),
            ),
            const SizedBox(height: 18),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: mpMuted, height: 1.5)),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
            ],
          ]),
        ),
      );
}

class TeamBadge extends StatelessWidget {
  const TeamBadge({super.key, required this.name, this.logo = '', this.size = 42});
  final String name;
  final String logo;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .06), borderRadius: BorderRadius.circular(14)),
        child: logo.isNotEmpty
            ? ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Image.network(logo, fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => _fallback()),
              )
            : _fallback(),
      );

  Widget _fallback() => Center(
        child: Text(name.trim().isEmpty ? '؟' : name.trim().substring(0, 1),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19, color: Colors.white)),
      );
}

class MatchCard extends StatelessWidget {
  const MatchCard({super.key, required this.match, this.isFavorite = false, this.onFavorite, this.onTap});
  final MatchItem match;
  final bool isFavorite;
  final VoidCallback? onFavorite;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final live = match.isLive;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(match.competition.isEmpty ? 'مباراة دولية' : match.competition,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: mpMuted, fontSize: 12))),
              if (live) Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(color: mpRed.withValues(alpha: .15), borderRadius: BorderRadius.circular(20)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  CircleAvatar(radius: 3, backgroundColor: mpRed),
                  SizedBox(width: 5),
                  Text('مباشر', style: TextStyle(color: Color(0xFFFF7080), fontSize: 11, fontWeight: FontWeight.w700)),
                ]),
              ) else Text(match.dateLabel, style: const TextStyle(color: mpMuted, fontSize: 11)),
              if (onFavorite != null) ...[
                const SizedBox(width: 4),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: onFavorite,
                  icon: Icon(isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: isFavorite ? const Color(0xFFFFC857) : mpMuted),
                ),
              ],
            ]),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _team(match.homeName, match.homeLogo, true)),
              Column(children: [
                Text(match.score, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(live && match.elapsed != null ? "${match.elapsed}'" : match.status.isNotEmpty ? match.status : 'لم تبدأ',
                    style: TextStyle(fontSize: 10, color: live ? const Color(0xFFFF7080) : mpMuted)),
              ]),
              Expanded(child: _team(match.awayName, match.awayLogo, false)),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _team(String name, String logo, bool alignStart) => Row(
        mainAxisAlignment: alignStart ? MainAxisAlignment.start : MainAxisAlignment.end,
        children: [
          if (alignStart) ...[
            TeamBadge(name: name, logo: logo, size: 38),
            const SizedBox(width: 9),
          ],
          Flexible(child: Text(name, textAlign: alignStart ? TextAlign.start : TextAlign.end,
              maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700))),
          if (!alignStart) ...[
            const SizedBox(width: 9),
            TeamBadge(name: name, logo: logo, size: 38),
          ],
        ],
      );
}

class CategoryChip extends StatelessWidget {
  const CategoryChip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: ChoiceChip(
          label: Text(label), selected: selected, onSelected: (_) => onTap(),
          backgroundColor: mpCard,
          selectedColor: mpRed.withValues(alpha: .2),
          labelStyle: TextStyle(color: selected ? Colors.white : mpMuted, fontWeight: FontWeight.w600, fontSize: 12),
          side: BorderSide(color: selected ? mpRed.withValues(alpha: .7) : Colors.white.withValues(alpha: .06)),
          showCheckmark: false,
        ),
      );
}
