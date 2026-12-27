import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/theatre.dart';
import '../state/cinema_controller.dart';

/// Category-smart Visit Log dialog:
/// Records WHEN visited (date), FOR WHAT (movie title, darshan/festival, dish eaten,
/// trip/occasion), AMOUNT SPENT (₹), optional star rating, and notes/with whom —
/// and auto-ticks the place/screen as Visited!
Future<void> showLogMovieDialog(
  BuildContext context,
  CinemaController controller, {
  required Theatre theatre,
  required ScreenItem screen,
}) async {
  final reasonCtrl = TextEditingController();
  final amountCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  final dateCtrl = TextEditingController(text: DateFormat('yyyy-MM-dd').format(DateTime.now()));
  int? rating;

  final suggestions = kPurposeSuggestions[theatre.placeType] ?? const <String>[];
  final label = kPurposeHints[theatre.placeType] ?? 'For What / Reason *';
  const amountPresets = [150, 250, 350, 500, 1000];

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${theatre.placeTypeEmoji} ${theatre.name}', style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w700)),
            Text(
              theatre.isTheatre
                  ? (screen.format.isNotEmpty ? '${screen.name} · ${screen.format} · ${theatre.city}' : '${screen.name} · ${theatre.city}')
                  : '${theatre.placeTypeLabel} · ${theatre.city}',
              style: TextStyle(fontSize: 12, color: Theme.of(ctx).colorScheme.primary),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: reasonCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: label,
                  hintText: theatre.isTheatre ? 'Movie title' : 'Enter reason or highlight',
                ),
              ),
              if (suggestions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: suggestions
                      .map((chip) => ActionChip(
                            label: Text(chip, style: const TextStyle(fontSize: 11)),
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              reasonCtrl.text = chip;
                              setState(() {});
                            },
                          ))
                      .toList(),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: dateCtrl,
                decoration: InputDecoration(
                  labelText: 'Date Visited',
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.calendar_today_rounded, size: 18),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: DateTime.now(),
                        firstDate: DateTime(1990),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        dateCtrl.text = DateFormat('yyyy-MM-dd').format(picked);
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: theatre.isTheatre
                      ? 'Money Spent (₹) — Ticket + Snacks'
                      : 'Money Spent (₹) (optional)',
                  hintText: 'e.g., 350',
                  prefixIcon: const Icon(Icons.currency_rupee_rounded, size: 18),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: amountPresets
                    .map((amt) => ActionChip(
                          label: Text('₹$amt', style: const TextStyle(fontSize: 11)),
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            amountCtrl.text = amt.toString();
                            setState(() {});
                          },
                        ))
                    .toList(),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int?>(
                value: rating,
                decoration: const InputDecoration(labelText: 'Rating (optional)'),
                items: const [
                  DropdownMenuItem(value: null, child: Text('No rating')),
                  DropdownMenuItem(value: 5, child: Text('★★★★★ (5/5)')),
                  DropdownMenuItem(value: 4, child: Text('★★★★☆ (4/5)')),
                  DropdownMenuItem(value: 3, child: Text('★★★☆☆ (3/5)')),
                  DropdownMenuItem(value: 2, child: Text('★★☆☆☆ (2/5)')),
                  DropdownMenuItem(value: 1, child: Text('★☆☆☆☆ (1/5)')),
                ],
                onChanged: (v) => setState(() => rating = v),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Notes / With Whom (optional)',
                  hintText: theatre.isTheatre
                      ? 'e.g., Row J center, family outing'
                      : 'e.g., Went with parents, morning crowd was light',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (reasonCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('Save & Mark Visited'),
          ),
        ],
      ),
    ),
  );

  if (saved == true && reasonCtrl.text.trim().isNotEmpty) {
    final reason = reasonCtrl.text.trim();
    final parsedAmt = double.tryParse(amountCtrl.text.trim()) ?? 0.0;
    final amountSpent = parsedAmt < 0 ? 0.0 : parsedAmt;

    await controller.logVisit(
      theatreId: theatre.id,
      screenId: screen.id,
      movie: reason,
      purpose: theatre.isTheatre ? '' : reason,
      watchedDate: dateCtrl.text.trim(),
      amountSpent: amountSpent,
      rating: rating,
      note: noteCtrl.text.trim(),
    );
    if (context.mounted) {
      final amtText = amountSpent > 0 ? ' · ${CinemaController.formatInr(amountSpent)}' : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved visit to ${theatre.name} ($reason$amtText)!')),
      );
    }
  }

  reasonCtrl.dispose();
  amountCtrl.dispose();
  noteCtrl.dispose();
  dateCtrl.dispose();
}
