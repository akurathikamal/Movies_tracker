import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/theatre.dart';
import '../state/cinema_controller.dart';
import '../theme/cinema_theme.dart';

class StatsBackupScreen extends StatelessWidget {
  const StatsBackupScreen({super.key, required this.controller});

  final CinemaController controller;

  Future<void> _showAccountDialog(BuildContext context, {required bool isRegister}) async {
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    String? errorMsg;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(isRegister ? 'Save Forever with Account' : 'Sign In to Restore'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isRegister
                    ? 'Link your local & cloud data to an email so you can restore all cities, visits, and movie logs on any phone forever.'
                    : 'Sign in with your account to pull your saved India places & visits.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: passCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password (min 6 chars)'),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 8),
                Text(errorMsg!, style: const TextStyle(color: CinemaColors.danger, fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                try {
                  if (isRegister) {
                    await controller.registerWithEmail(emailCtrl.text, passCtrl.text);
                  } else {
                    await controller.signInWithEmail(emailCtrl.text, passCtrl.text);
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                } catch (e) {
                  setState(() => errorMsg = e.toString());
                }
              },
              child: Text(isRegister ? 'Create & Sync' : 'Sign In'),
            ),
          ],
        ),
      ),
    );

    emailCtrl.dispose();
    passCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = controller;
    final sync = ctrl.syncState;
    final stats = ctrl.stats;
    final lastSyncLabel = sync.lastSyncedAt != null
        ? DateFormat('d MMM yyyy, h:mm a').format(sync.lastSyncedAt!)
        : 'Not synced yet';

    final byCity = <String, List<Theatre>>{};
    for (final t in ctrl.theatres) {
      byCity.putIfAbsent(t.city, () => []).add(t);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
      children: [
        const Text('Sync, Backup & Progress', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text(
          'Local SQLite saves every visit immediately offline. When internet is available, changes auto-sync to your Firebase Cloud Firestore project (flutter-beng).',
          style: TextStyle(fontSize: 13, color: CinemaColors.darkMuted),
        ),
        const SizedBox(height: 14),

        // Cloud Sync Status Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      sync.phase == SyncPhase.synced
                          ? Icons.cloud_done_rounded
                          : (sync.cloudConfigured ? Icons.cloud_queue_rounded : Icons.storage_rounded),
                      color: sync.phase == SyncPhase.error ? CinemaColors.danger : CinemaColors.seen,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        sync.cloudConfigured ? 'Firebase Cloud Sync (flutter-beng)' : 'Local SQLite Active',
                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(sync.message, style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 6),
                Text('Pending offline changes: ${sync.pendingCount}', style: const TextStyle(fontSize: 12, color: CinemaColors.darkMuted)),
                Text('Last cloud sync: $lastSyncLabel', style: const TextStyle(fontSize: 12, color: CinemaColors.darkMuted)),
                if (sync.userEmail != null)
                  Text('Signed in as: ${sync.userEmail}', style: const TextStyle(fontSize: 12, color: CinemaColors.seen)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: sync.cloudConfigured ? ctrl.syncNow : null,
                      icon: const Icon(Icons.sync_rounded, size: 18),
                      label: const Text('Sync Now'),
                    ),
                    if (sync.cloudConfigured && (sync.userEmail == null)) ...[
                      OutlinedButton(
                        onPressed: () => _showAccountDialog(context, isRegister: true),
                        child: const Text('Link Email Account'),
                      ),
                      TextButton(
                        onPressed: () => _showAccountDialog(context, isRegister: false),
                        child: const Text('Sign In'),
                      ),
                    ] else if (sync.cloudConfigured && sync.userEmail != null)
                      OutlinedButton(
                        onPressed: ctrl.signOut,
                        child: const Text('Sign Out'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // JSON Backup Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Personal JSON Backup', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                const Text(
                  'Keep your own copy in Google Drive or Files anytime.',
                  style: TextStyle(fontSize: 12.5, color: CinemaColors.darkMuted),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: ctrl.exportBackup,
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: const Text('Export JSON'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final ok = await ctrl.importBackup();
                        if (ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Backup restored!')),
                          );
                        }
                      },
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('Import JSON'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // All-Time Spending Summary
        const Text('All-Time Spending Summary', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total Spent (All Time)', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    Text(
                      CinemaController.formatInr(stats.totalSpentAllTime),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Movies: ${CinemaController.formatInr(stats.movieSpentAllTime)} (${stats.moviesLoggedAllTime} movies across ${stats.uniqueTheatresLoggedAllTime} theatres)',
                  style: const TextStyle(fontSize: 12, color: CinemaColors.darkMuted),
                ),
                Text(
                  'Other places (temples, food, spots): ${CinemaController.formatInr(stats.otherSpentAllTime)}',
                  style: const TextStyle(fontSize: 12, color: CinemaColors.darkMuted),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Progress by Category
        const Text('Progress by Category', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                _BreakdownRow(label: '🎬 Theatres', seen: stats.theatresSeen, total: stats.theatresTotal, color: CinemaColors.gold),
                _BreakdownRow(label: '🛕 Temples', seen: stats.templesSeen, total: stats.templesTotal, color: CinemaColors.seen),
                _BreakdownRow(label: '🍽 Food Places', seen: stats.foodSeen, total: stats.foodTotal, color: CinemaColors.gold),
                _BreakdownRow(label: '🌄 Beautiful Places', seen: stats.beautifulSeen, total: stats.beautifulTotal, color: CinemaColors.seen),
                const Divider(height: 18),
                Text(
                  'Total: ${stats.placesSeen}/${stats.placesTotal} places · ${stats.screensSeen}/${stats.screensTotal} screens · ${stats.visitsLogged} visits logged',
                  style: const TextStyle(fontSize: 12, color: CinemaColors.darkMuted),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Progress by City
        const Text('Progress by City', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: byCity.entries.map((entry) {
                final seen = entry.value.where((t) => t.isSeen).length;
                return _BreakdownRow(
                  label: entry.key,
                  seen: seen,
                  total: entry.value.length,
                  color: CinemaColors.seen,
                );
              }).toList(),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Danger zone
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: CinemaColors.danger),
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Reset visited progress?'),
                        content: const Text('This clears all ticks and visit logs. Your custom places and screens stay.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reset')),
                        ],
                      ),
                    );
                    if (confirm == true) await ctrl.resetProgressOnly();
                  },
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: const Text('Reset visited progress'),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: CinemaColors.danger),
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Restore default directory?'),
                        content: const Text('This restores all 324 default places across 10 cities and clears local progress.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Restore')),
                        ],
                      ),
                    );
                    if (confirm == true) await ctrl.restoreDefaultDirectory();
                  },
                  icon: const Icon(Icons.delete_sweep_rounded, size: 18),
                  label: const Text('Restore default list'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.label,
    required this.seen,
    required this.total,
    required this.color,
  });

  final String label;
  final int seen;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ratio = total == 0 ? 0.0 : seen / total;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              Text('$seen / $total', style: const TextStyle(fontSize: 12, color: CinemaColors.darkMuted)),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(value: ratio, minHeight: 6, color: color),
          ),
        ],
      ),
    );
  }
}
