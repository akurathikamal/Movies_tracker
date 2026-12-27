import 'package:flutter/material.dart';

import '../models/theatre.dart';
import '../state/cinema_controller.dart';
import '../theme/cinema_theme.dart';
import '../utils/maps_helper.dart';
import '../widgets/log_movie_dialog.dart';
import 'theatre_detail_sheet.dart';

class DirectoryScreen extends StatefulWidget {
  const DirectoryScreen({super.key, required this.controller});

  final CinemaController controller;

  @override
  State<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends State<DirectoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showVisitedToast(Theatre t, bool wasSeen) {
    final msg = wasSeen
        ? 'Unmarked ${t.name}'
        : (t.isMultiScreen
            ? 'Marked ${t.name} as visited — tap Screens to tick exact auditoriums!'
            : 'Marked ${t.name} as visited!');
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          duration: const Duration(seconds: 3),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => widget.controller.toggleTheatreSeen(t),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final stats = ctrl.stats;
    final list = ctrl.filteredTheatres;
    final cities = ctrl.availableCities;
    final groups = ctrl.availableGroups;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        _StatsHeader(controller: ctrl, stats: stats, dash: ctrl.dashboardStats),
        const SizedBox(height: 12),

        // 2 PROMINENT DROPDOWNS: CITY & PLACE CATEGORY
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: ctrl.selectedCity == 'all' || cities.contains(ctrl.selectedCity)
                    ? ctrl.selectedCity
                    : 'all',
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'City',
                  prefixIcon: Icon(Icons.location_city_rounded, size: 19),
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
                items: [
                  const DropdownMenuItem(value: 'all', child: Text('All Cities', overflow: TextOverflow.ellipsis)),
                  ...cities.map((c) => DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis))),
                ],
                onChanged: (v) {
                  if (v != null) ctrl.setCity(v);
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: ctrl.selectedPlaceType,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  prefixIcon: Icon(Icons.category_rounded, size: 19),
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('All Categories', overflow: TextOverflow.ellipsis)),
                  DropdownMenuItem(value: 'theatre', child: Text('🎬 Theatres', overflow: TextOverflow.ellipsis)),
                  DropdownMenuItem(value: 'temple', child: Text('🛕 Temples', overflow: TextOverflow.ellipsis)),
                  DropdownMenuItem(value: 'food', child: Text('🍽 Food Places', overflow: TextOverflow.ellipsis)),
                  DropdownMenuItem(value: 'beautiful', child: Text('🌄 Beautiful Places', overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) {
                  if (v != null) ctrl.setPlaceType(v);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        TextField(
          controller: _searchCtrl,
          onChanged: ctrl.setSearch,
          decoration: InputDecoration(
            hintText: 'Search temple, theatre, restaurant, spot, city, or visit note...',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: ctrl.search.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      ctrl.setSearch('');
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: 8),

        // Status chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FilterChip(
                label: 'All Status',
                selected: ctrl.status == 'all',
                onTap: () => ctrl.setStatus('all'),
              ),
              const SizedBox(width: 6),
              _FilterChip(
                label: 'Not Visited',
                selected: ctrl.status == 'unseen',
                onTap: () => ctrl.setStatus(ctrl.status == 'unseen' ? 'all' : 'unseen'),
              ),
              const SizedBox(width: 6),
              _FilterChip(
                label: 'Visited',
                selected: ctrl.status == 'seen',
                onTap: () => ctrl.setStatus(ctrl.status == 'seen' ? 'all' : 'seen'),
              ),
              if (ctrl.selectedPlaceType == 'all' || ctrl.selectedPlaceType == 'theatre') ...[
                const SizedBox(width: 6),
                _FilterChip(
                  label: 'All Screens Done',
                  selected: ctrl.status == 'completed',
                  onTap: () => ctrl.setStatus(ctrl.status == 'completed' ? 'all' : 'completed'),
                ),
              ],
            ],
          ),
        ),

        if (groups.length > 1) ...[
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterChip(
                  label: 'All Sub-groups',
                  selected: ctrl.group == 'all',
                  onTap: () => ctrl.setGroup('all'),
                  subtle: true,
                ),
                ...groups.map((g) {
                  final gItems = ctrl.theatres.where((t) =>
                      (ctrl.selectedCity == 'all' || t.city == ctrl.selectedCity) &&
                      (ctrl.selectedPlaceType == 'all' || t.placeType == ctrl.selectedPlaceType) &&
                      t.groupName == g);
                  final seen = gItems.where((t) => t.isSeen).length;
                  return Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: _FilterChip(
                      label: '$g ($seen/${gItems.length})',
                      selected: ctrl.group == g,
                      onTap: () => ctrl.setGroup(ctrl.group == g ? 'all' : g),
                      subtle: true,
                    ),
                  );
                }),
              ],
            ),
          ),
        ],

        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              'Showing ${list.length} ${list.length == 1 ? 'place' : 'places'}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
            ),
            if (ctrl.selectedCity != 'all' ||
                ctrl.selectedPlaceType != 'all' ||
                ctrl.status != 'all' ||
                ctrl.group != 'all' ||
                ctrl.search.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: TextButton(
                  onPressed: () {
                    _searchCtrl.clear();
                    ctrl.resetFilters();
                  },
                  style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                  child: const Text('Reset', style: TextStyle(fontSize: 12)),
                ),
              ),
            const Spacer(),
            DropdownButtonHideUnderline(
              child: DropdownButton<SortMode>(
                value: ctrl.sortMode,
                isDense: true,
                onChanged: (mode) {
                  if (mode != null) ctrl.setSortMode(mode);
                },
                items: const [
                  DropdownMenuItem(value: SortMode.directory, child: Text('Directory Order', style: TextStyle(fontSize: 12.5))),
                  DropdownMenuItem(value: SortMode.name, child: Text('Name (A–Z)', style: TextStyle(fontSize: 12.5))),
                  DropdownMenuItem(value: SortMode.seenFirst, child: Text('Visited First', style: TextStyle(fontSize: 12.5))),
                  DropdownMenuItem(value: SortMode.unseenFirst, child: Text('Unvisited First', style: TextStyle(fontSize: 12.5))),
                  DropdownMenuItem(value: SortMode.mostScreens, child: Text('Most Screens', style: TextStyle(fontSize: 12.5))),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (list.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  const Icon(Icons.explore_off_rounded, size: 42, color: CinemaColors.gold),
                  const SizedBox(height: 10),
                  const Text('No places match your filters', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () {
                      _searchCtrl.clear();
                      ctrl.resetFilters();
                    },
                    child: const Text('Reset filters'),
                  ),
                ],
              ),
            ),
          )
        else
          ..._buildGroupedCards(context, ctrl, list),
      ],
    );
  }

  List<Widget> _buildGroupedCards(BuildContext context, CinemaController ctrl, List<Theatre> list) {
    if (ctrl.sortMode != SortMode.directory) {
      return list
          .map((t) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _PlaceCard(
                  theatre: t,
                  controller: ctrl,
                  onToggle: () async {
                    final wasSeen = t.isSeen;
                    await ctrl.toggleTheatreSeen(t);
                    if (mounted) _showVisitedToast(t, wasSeen);
                  },
                ),
              ))
          .toList();
    }

    final widgets = <Widget>[];
    String? lastCity;
    String? lastType;

    for (final t in list) {
      final showCityHeader = ctrl.selectedCity == 'all' && t.city != lastCity;
      if (showCityHeader) {
        lastCity = t.city;
        lastType = null;
        final cityItems = list.where((x) => x.city == t.city).toList();
        final citySeen = cityItems.where((x) => x.isSeen).length;
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(t.city, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    Text(
                      '$citySeen/${cityItems.length} visited',
                      style: const TextStyle(fontSize: 12, color: CinemaColors.darkMuted),
                    ),
                  ],
                ),
                const Divider(height: 10),
              ],
            ),
          ),
        );
      }

      if (t.placeType != lastType) {
        lastType = t.placeType;
        final sectionItems = list
            .where((x) => (ctrl.selectedCity != 'all' || x.city == t.city) && x.placeType == t.placeType)
            .toList();
        final seen = sectionItems.where((x) => x.isSeen).length;
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${t.placeTypeEmoji} ${t.placeTypeLabel}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                Text(
                  '$seen/${sectionItems.length} visited',
                  style: const TextStyle(fontSize: 11.5, color: CinemaColors.darkMuted),
                ),
              ],
            ),
          ),
        );
      }

      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _PlaceCard(
            theatre: t,
            controller: ctrl,
            onToggle: () async {
              final wasSeen = t.isSeen;
              await ctrl.toggleTheatreSeen(t);
              if (mounted) _showVisitedToast(t, wasSeen);
            },
          ),
        ),
      );
    }

    return widgets;
  }
}

class _StatsHeader extends StatelessWidget {
  const _StatsHeader({
    required this.controller,
    required this.stats,
    required this.dash,
  });

  final CinemaController controller;
  final OverallStats stats;
  final DashboardStats dash;

  @override
  Widget build(BuildContext context) {
    final pPct = (stats.placeRatio * 100).round();
    final sPct = (stats.screenRatio * 100).round();
    final years = controller.availableLogYears;
    final periodLabel = dash.selectedYear == null ? 'All Time' : '${dash.selectedYear}';
    final gold = Theme.of(context).colorScheme.primary;
    final seen = Theme.of(context).colorScheme.secondary;

    return Column(
      children: [
        // Home Screen Yearly & All-Time Dashboard Card
        Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: gold.withValues(alpha: 0.45), width: 1.2),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.dashboard_rounded, size: 18, color: gold),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'MY DASHBOARD',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.6),
                      ),
                    ),
                    DropdownButtonHideUnderline(
                      child: DropdownButton<int?>(
                        value: dash.selectedYear,
                        isDense: true,
                        onChanged: controller.setDashboardYear,
                        items: [
                          ...years.map(
                            (y) => DropdownMenuItem<int?>(
                              value: y,
                              child: Text('$y', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: gold)),
                            ),
                          ),
                          DropdownMenuItem<int?>(
                            value: null,
                            child: Text('All Time', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: gold)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Highlighted Total Money Spent
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: gold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: gold.withValues(alpha: 0.32)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TOTAL SPENT ($periodLabel)',
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: CinemaColors.darkMuted),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        CinemaController.formatInr(dash.totalSpent),
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: gold, height: 1.1),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Movies: ${CinemaController.formatInr(dash.movieSpent)}  ·  Other visits: ${CinemaController.formatInr(dash.otherSpent)}',
                        style: const TextStyle(fontSize: 11.5, color: CinemaColors.darkMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _DashMetricBox(
                        icon: '🎬',
                        label: 'Movies ($periodLabel)',
                        value: '${dash.moviesCount}',
                        sub: dash.moviesCount > 0
                            ? 'Avg ${CinemaController.formatInr(dash.avgMovieCost)}/movie'
                            : 'Log a movie to track',
                        accentColor: gold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _DashMetricBox(
                        icon: '🏛',
                        label: 'Theatres ($periodLabel)',
                        value: '${dash.uniqueTheatresInPeriod}',
                        sub: '${stats.theatresSeen}/${stats.theatresTotal} total ticked',
                        accentColor: seen,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _DashMetricBox(
                        icon: '🧾',
                        label: 'Visits Logged',
                        value: '${dash.visitsCount}',
                        sub: '${dash.uniquePlacesInPeriod} unique places',
                        accentColor: seen,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _DashMetricBox(
                        icon: '🎟',
                        label: 'Screens Ticked',
                        value: '${stats.screensSeen}/${stats.screensTotal}',
                        sub: '$sPct% complete',
                        accentColor: gold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Progress overview card
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Overall Places Visited', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                    Text(
                      '${stats.placesSeen}/${stats.placesTotal} ($pPct%)',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: seen),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: stats.placeRatio,
                    minHeight: 6,
                    color: seen,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _MiniMetric(label: '🎬 Theatres', value: '${stats.theatresSeen}/${stats.theatresTotal}'),
                    _MiniMetric(label: '🛕 Temples', value: '${stats.templesSeen}/${stats.templesTotal}'),
                    _MiniMetric(label: '🍽 Food', value: '${stats.foodSeen}/${stats.foodTotal}'),
                    _MiniMetric(label: '🌄 Places', value: '${stats.beautifulSeen}/${stats.beautifulTotal}'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DashMetricBox extends StatelessWidget {
  const _DashMetricBox({
    required this.icon,
    required this.label,
    required this.value,
    required this.sub,
    required this.accentColor,
  });

  final String icon;
  final String label;
  final String value;
  final String sub;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$icon $label', style: const TextStyle(fontSize: 10.5, color: CinemaColors.darkMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 3),
          Text(value, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: accentColor)),
          Text(sub, style: const TextStyle(fontSize: 10.5, color: CinemaColors.darkMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 10.5, color: CinemaColors.darkMuted)),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.subtle = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool subtle;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontSize: subtle ? 11.5 : 12)),
      selected: selected,
      onSelected: (_) => onTap(),
      visualDensity: VisualDensity.compact,
      showCheckmark: false,
    );
  }
}

class _PlaceCard extends StatelessWidget {
  const _PlaceCard({
    required this.theatre,
    required this.controller,
    required this.onToggle,
  });

  final Theatre theatre;
  final CinemaController controller;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final t = theatre;
    final latestLog = controller.latestLogForTheatre(t.id);
    final isExpanded = t.isMultiScreen && controller.expandedTheatreIds.contains(t.id);
    final seenColor = Theme.of(context).colorScheme.secondary;
    final goldColor = Theme.of(context).colorScheme.primary;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: t.isSeen ? seenColor.withValues(alpha: 0.55) : Theme.of(context).dividerColor,
          width: t.isSeen ? 1.3 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: onToggle,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: t.isPartial
                          ? goldColor.withValues(alpha: 0.16)
                          : (t.isSeen ? seenColor : Colors.transparent),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: t.isPartial
                            ? goldColor
                            : (t.isSeen ? seenColor : CinemaColors.darkMuted),
                        width: 2,
                      ),
                    ),
                    child: t.isPartial
                        ? Icon(Icons.remove_rounded, size: 18, color: goldColor)
                        : (t.isSeen
                            ? const Icon(Icons.check_rounded, size: 18, color: Colors.black)
                            : null),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: t.isTheatre
                        ? () => showTheatreDetailSheet(context, controller, t.id)
                        : () => showLogMovieDialog(context, controller, theatre: t, screen: t.screens.first),
                    borderRadius: BorderRadius.circular(8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(t.name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                            if (t.isSeen)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: (t.isPartial ? goldColor : seenColor).withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  t.isPartial
                                      ? '${t.seenScreensCount}/${t.screens.length} screens'
                                      : (t.isTheatre ? 'SEEN' : 'VISITED'),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: t.isPartial ? goldColor : seenColor,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${t.area} · ${t.city}',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.68),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 5,
                          runSpacing: 4,
                          children: [
                            _TagChip(label: '${t.placeTypeEmoji} ${t.placeTypeLabel}'),
                            if (t.isTheatre)
                              _TagChip(label: t.screens.length == 1 ? '1 screen' : '${t.screens.length} screens'),
                            ...t.specialFormatHighlights.map((f) => _TagChip(label: f, accent: true)),
                            if (t.note.isNotEmpty) _TagChip(label: t.note, accent: !t.isTheatre),
                          ],
                        ),
                        if (latestLog != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            '✓ ${latestLog.displayReason}${latestLog.amountSpent > 0 ? ' · ${CinemaController.formatInr(latestLog.amountSpent)}' : ''}${latestLog.watchedDate.isNotEmpty ? ' · ${latestLog.watchedDate}' : ''}${latestLog.note.isNotEmpty ? ' — ${latestLog.note}' : ''}',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: seenColor),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 16),
            Row(
              children: [
                if (t.isMultiScreen)
                  TextButton.icon(
                    onPressed: () => controller.toggleExpanded(t.id),
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    icon: Icon(isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18),
                    label: Text(
                      isExpanded ? 'Hide' : 'Screens (${t.seenScreensCount}/${t.screens.length})',
                      style: const TextStyle(fontSize: 12),
                    ),
                  )
                else
                  TextButton.icon(
                    onPressed: () => showLogMovieDialog(
                      context,
                      controller,
                      theatre: t,
                      screen: t.screens.first,
                    ),
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    icon: const Icon(Icons.edit_calendar_rounded, size: 16),
                    label: Text(
                      t.isTheatre ? 'Log movie' : 'Log visit',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                const Spacer(),
                IconButton(
                  tooltip: 'Open in Google Maps',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => MapsHelper.openInGoogleMaps(context, t),
                  icon: const Icon(Icons.place_outlined, size: 19),
                ),
                IconButton(
                  tooltip: 'Directions in Google Maps',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => MapsHelper.openDirections(context, t),
                  icon: Icon(Icons.directions_rounded, size: 19, color: goldColor),
                ),
                if (t.isTheatre)
                  IconButton(
                    tooltip: 'Manage screens',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => showTheatreDetailSheet(context, controller, t.id),
                    icon: const Icon(Icons.tune_rounded, size: 18),
                  )
                else if (latestLog != null)
                  IconButton(
                    tooltip: 'Log another visit',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => showLogMovieDialog(context, controller, theatre: t, screen: t.screens.first),
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                  ),
              ],
            ),
            if (isExpanded) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: t.screens.map((s) {
                  final log = controller.latestLogForScreen(s.id);
                  return FilterChip(
                    selected: s.isSeen,
                    onSelected: (_) => controller.toggleScreenSeen(t, s),
                    checkmarkColor: seenColor,
                    selectedColor: seenColor.withValues(alpha: 0.16),
                    label: Text(
                      s.format.isNotEmpty ? '${s.name} · ${s.format}' : s.name,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    tooltip: log != null ? 'Last movie: ${log.movie}' : 'Tap to tick ${s.name}',
                  );
                }).toList(),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (t.seenScreensCount < t.screens.length)
                    TextButton(
                      onPressed: () => controller.setAllScreensSeen(t, true),
                      child: const Text('Tick all', style: TextStyle(fontSize: 12)),
                    ),
                  if (t.seenScreensCount > 0)
                    TextButton(
                      onPressed: () => controller.setAllScreensSeen(t, false),
                      child: const Text('Clear', style: TextStyle(fontSize: 12)),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({required this.label, this.accent = false});
  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final gold = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: accent
            ? gold.withValues(alpha: 0.12)
            : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: accent ? gold.withValues(alpha: 0.35) : Theme.of(context).dividerColor,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w500,
          color: accent ? gold : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.78),
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
