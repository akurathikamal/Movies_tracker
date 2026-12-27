import 'package:flutter/material.dart';

import '../state/cinema_controller.dart';
import '../theme/cinema_theme.dart';

class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key, required this.controller});

  final CinemaController controller;

  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final logs = ctrl.filteredLogs;
    final cities = ctrl.availableCities;
    final filteredTotal = logs.fold<double>(0.0, (sum, l) => sum + l.amountSpent);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        const Text('Visit Diary', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          'Movies, temple darshans, food outings & trips — with date and reason.',
          style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.68)),
        ),
        const SizedBox(height: 12),

        // 2 dropdown filters for Visit Diary too
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: ctrl.diaryCity == 'all' || cities.contains(ctrl.diaryCity) ? ctrl.diaryCity : 'all',
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'City',
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                ),
                items: [
                  const DropdownMenuItem(value: 'all', child: Text('All Cities')),
                  ...cities.map((c) => DropdownMenuItem(value: c, child: Text(c))),
                ],
                onChanged: (v) {
                  if (v != null) ctrl.setDiaryCity(v);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: ctrl.diaryPlaceType,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                ),
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('All Categories')),
                  DropdownMenuItem(value: 'theatre', child: Text('🎬 Theatres')),
                  DropdownMenuItem(value: 'temple', child: Text('🛕 Temples')),
                  DropdownMenuItem(value: 'food', child: Text('🍽 Food Places')),
                  DropdownMenuItem(value: 'beautiful', child: Text('🌄 Beautiful Places')),
                ],
                onChanged: (v) {
                  if (v != null) ctrl.setDiaryPlaceType(v);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        TextField(
          controller: _searchCtrl,
          onChanged: ctrl.setDiarySearch,
          decoration: InputDecoration(
            hintText: 'Search movie, darshan, dish, place, or city...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: ctrl.diarySearch.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      ctrl.setDiarySearch('');
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: 10),
        if (logs.isNotEmpty) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${logs.length} ${logs.length == 1 ? 'visit' : 'visits'} shown',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  Text(
                    'Total Spent: ${CinemaController.formatInr(filteredTotal)}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ] else
          const SizedBox(height: 4),

        if (logs.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  const Icon(Icons.menu_book_rounded, size: 42, color: CinemaColors.gold),
                  const SizedBox(height: 10),
                  Text(
                    ctrl.logs.isEmpty ? 'No visits logged yet' : 'No matching entries',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Tap “Log visit” or “Log movie” on any place in the Directory to save when and why you went.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: CinemaColors.darkMuted),
                  ),
                ],
              ),
            ),
          )
        else
          ...logs.map((log) {
            final t = ctrl.theatreById(log.theatreId);
            final s = ctrl.screenById(t, log.screenId);
            final venue = t != null
                ? '${t.placeTypeEmoji} ${t.name}${t.isTheatre && s != null ? ' · ${s.name}' : ''} — ${t.area}, ${t.city}'
                : 'Removed place';

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(log.displayReason, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          ),
                          if (log.amountSpent > 0)
                            Container(
                              margin: const EdgeInsets.only(right: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                CinemaController.formatInr(log.amountSpent),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                            ),
                          if (log.watchedDate.isNotEmpty)
                            Text(log.watchedDate, style: const TextStyle(fontSize: 12, color: CinemaColors.darkMuted)),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(venue, style: const TextStyle(fontSize: 12.5, color: CinemaColors.darkMuted)),
                      if (log.note.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text('“${log.note}”', style: const TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic)),
                      ],
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          if (log.rating != null && log.rating! > 0)
                            Row(
                              children: List.generate(
                                5,
                                (i) => Icon(
                                  i < log.rating! ? Icons.star_rounded : Icons.star_outline_rounded,
                                  size: 16,
                                  color: CinemaColors.gold,
                                ),
                              ),
                            ),
                          const Spacer(),
                          TextButton(
                            onPressed: () async {
                              await ctrl.deleteLog(log.id);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Removed "${log.displayReason}"')),
                                );
                              }
                            },
                            child: const Text('Remove', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}
