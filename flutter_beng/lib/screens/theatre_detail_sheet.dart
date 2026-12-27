import 'package:flutter/material.dart';

import '../models/theatre.dart';
import '../state/cinema_controller.dart';
import '../theme/cinema_theme.dart';
import '../utils/maps_helper.dart';
import '../widgets/log_movie_dialog.dart';

Future<void> showTheatreDetailSheet(
  BuildContext context,
  CinemaController controller,
  String theatreId,
) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollCtrl) => _TheatreDetailContent(
        controller: controller,
        theatreId: theatreId,
        scrollController: scrollCtrl,
      ),
    ),
  );
}

class _TheatreDetailContent extends StatelessWidget {
  const _TheatreDetailContent({
    required this.controller,
    required this.theatreId,
    required this.scrollController,
  });

  final CinemaController controller;
  final String theatreId;
  final ScrollController scrollController;

  Future<void> _showAddOrEditScreenDialog(
    BuildContext context,
    Theatre theatre, {
    ScreenItem? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? 'Screen ${theatre.screens.length + 1}');
    final formatCtrl = TextEditingController(text: existing?.format ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Add Screen' : 'Edit Screen'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Screen Name'),
              autofocus: true,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: formatCtrl,
              decoration: const InputDecoration(
                labelText: 'Format (optional)',
                hintText: 'IMAX, 4DX, Dolby Atmos, Onyx LED...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (saved == true && nameCtrl.text.trim().isNotEmpty) {
      if (existing == null) {
        await controller.addScreen(theatre, nameCtrl.text.trim(), formatCtrl.text.trim());
      } else {
        await controller.updateScreen(
          existing,
          name: nameCtrl.text.trim(),
          format: formatCtrl.text.trim(),
        );
      }
    }

    nameCtrl.dispose();
    formatCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final t = controller.theatreById(theatreId);
        if (t == null) {
          return const Center(child: Text('Theatre not found'));
        }

        return Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: CinemaColors.darkMuted.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text(t.area, style: const TextStyle(fontSize: 13, color: CinemaColors.darkMuted)),
                        const SizedBox(height: 4),
                        Text(
                          '${t.groupName} · ${t.seenScreensCount}/${t.screens.length} screens ticked',
                          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => MapsHelper.openInGoogleMaps(context, t),
                    icon: const Icon(Icons.place_outlined, size: 18),
                    label: const Text('Maps'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => MapsHelper.openDirections(context, t),
                    icon: const Icon(Icons.directions_rounded, size: 18),
                    label: const Text('Directions'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _showAddOrEditScreenDialog(context, t),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add Screen'),
                  ),
                  if (t.seenScreensCount < t.screens.length)
                    TextButton(
                      onPressed: () => controller.setAllScreensSeen(t, true),
                      child: const Text('Tick all'),
                    ),
                  if (t.seenScreensCount > 0)
                    TextButton(
                      onPressed: () => controller.setAllScreensSeen(t, false),
                      child: const Text('Clear all'),
                    ),
                ],
              ),
            ),
            const Divider(height: 12),
            Expanded(
              child: ListView.separated(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: t.screens.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, idx) {
                  final s = t.screens[idx];
                  final latest = controller.latestLogForScreen(s.id);
                  final seenColor = Theme.of(context).colorScheme.secondary;

                  return Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: s.isSeen ? seenColor.withValues(alpha: 0.55) : Theme.of(context).dividerColor,
                      ),
                    ),
                    child: ListTile(
                      leading: Checkbox(
                        value: s.isSeen,
                        activeColor: seenColor,
                        onChanged: (_) => controller.toggleScreenSeen(t, s),
                      ),
                      title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        [
                          if (s.format.isNotEmpty) s.format,
                          if (latest != null) '🎬 ${latest.movie}',
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => controller.toggleScreenSeen(t, s),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Log movie',
                            icon: const Icon(Icons.movie_creation_outlined, size: 20),
                            onPressed: () => showLogMovieDialog(context, controller, theatre: t, screen: s),
                          ),
                          PopupMenuButton<String>(
                            onSelected: (val) async {
                              if (val == 'edit') {
                                await _showAddOrEditScreenDialog(context, t, existing: s);
                              } else if (val == 'delete' && t.screens.length > 1) {
                                await controller.deleteScreen(s.id);
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(value: 'edit', child: Text('Rename / edit format')),
                              if (t.screens.length > 1)
                                const PopupMenuItem(value: 'delete', child: Text('Delete screen')),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
