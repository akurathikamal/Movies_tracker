import 'package:flutter/material.dart';

import '../models/theatre.dart';
import '../state/cinema_controller.dart';
import '../theme/cinema_theme.dart';
import '../widgets/add_theatre_dialog.dart';
import 'diary_screen.dart';
import 'directory_screen.dart';
import 'stats_backup_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});

  final CinemaController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;

  Widget _buildSyncChip(SyncState sync) {
    final Color color;
    final IconData icon;
    final String tooltip;

    switch (sync.phase) {
      case SyncPhase.synced:
        color = CinemaColors.seen;
        icon = Icons.cloud_done_rounded;
        tooltip = 'Saved locally & synced to Firebase Cloud (flutter-beng)';
        break;
      case SyncPhase.syncing:
        color = CinemaColors.gold;
        icon = Icons.sync_rounded;
        tooltip = 'Syncing with Firebase Cloud...';
        break;
      case SyncPhase.offlinePending:
        color = CinemaColors.gold;
        icon = Icons.cloud_queue_rounded;
        tooltip = sync.message;
        break;
      case SyncPhase.error:
        color = CinemaColors.danger;
        icon = Icons.cloud_off_rounded;
        tooltip = sync.message;
        break;
      case SyncPhase.localOnly:
        color = CinemaColors.seen;
        icon = Icons.storage_rounded;
        tooltip = sync.message;
        break;
    }

    return IconButton(
      tooltip: tooltip,
      onPressed: () => setState(() => _tabIndex = 2),
      icon: Badge(
        isLabelVisible: sync.pendingCount > 0,
        label: Text('${sync.pendingCount}'),
        child: Icon(icon, color: color, size: 22),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final pages = [
      DirectoryScreen(controller: ctrl),
      DiaryScreen(controller: ctrl),
      StatsBackupScreen(controller: ctrl),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.45),
                ),
              ),
              child: Icon(
                Icons.explore_rounded,
                size: 18,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'flutter beng',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.1),
                ),
                Text(
                  'India Theatres, Temples, Food & Places',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w400, color: CinemaColors.darkMuted),
                ),
              ],
            ),
          ],
        ),
        actions: [
          _buildSyncChip(ctrl.syncState),
          IconButton(
            tooltip: 'Toggle theme',
            onPressed: ctrl.toggleTheme,
            icon: Icon(
              ctrl.themeMode == ThemeMode.dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'export') {
                await ctrl.exportBackup();
              } else if (value == 'import') {
                final ok = await ctrl.importBackup();
                if (ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Backup imported into local database!')),
                  );
                }
              } else if (value == 'sync') {
                await ctrl.syncNow();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'sync', child: Text('Sync with cloud now')),
              PopupMenuItem(value: 'export', child: Text('Export JSON backup')),
              PopupMenuItem(value: 'import', child: Text('Import JSON backup')),
            ],
          ),
        ],
      ),
      body: ctrl.isLoading
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(index: _tabIndex, children: pages),
      floatingActionButton: _tabIndex == 0
          ? FloatingActionButton.extended(
              onPressed: () => showAddTheatreDialog(context, ctrl),
              icon: const Icon(Icons.add_location_alt_rounded),
              label: const Text('Add Place'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded),
            label: 'Directory',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: ctrl.logs.isNotEmpty,
              label: Text('${ctrl.logs.length}'),
              child: const Icon(Icons.menu_book_outlined),
            ),
            selectedIcon: const Icon(Icons.menu_book_rounded),
            label: 'Visit Diary',
          ),
          const NavigationDestination(
            icon: Icon(Icons.cloud_outlined),
            selectedIcon: Icon(Icons.cloud_done_rounded),
            label: 'Sync & Stats',
          ),
        ],
      ),
    );
  }
}
