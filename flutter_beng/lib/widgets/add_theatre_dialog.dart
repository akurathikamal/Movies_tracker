import 'package:flutter/material.dart';

import '../models/theatre.dart';
import '../state/cinema_controller.dart';

Future<void> showAddTheatreDialog(BuildContext context, CinemaController controller) async {
  final nameCtrl = TextEditingController();
  final areaCtrl = TextEditingController();
  final screensCtrl = TextEditingController(text: '1');
  final noteCtrl = TextEditingController();

  var city = controller.selectedCity == 'all' ? 'Bengaluru' : controller.selectedCity;
  var placeType = controller.selectedPlaceType == 'all' ? 'theatre' : controller.selectedPlaceType;
  var groupName = placeType == 'theatre'
      ? kSingleGroups.first
      : (kDefaultGroupsByType[placeType]?.first ?? 'Highlights');

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final groups = placeType == 'theatre'
            ? [...kSingleGroups, ...kMultiplexGroups, 'Classic Single Screens', 'Iconic Multiplexes']
            : (kDefaultGroupsByType[placeType] ?? ['Highlights']);
        if (!groups.contains(groupName)) groupName = groups.first;

        return AlertDialog(
          title: const Text('Add a Place'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: city,
                  decoration: const InputDecoration(labelText: 'City'),
                  items: kCities.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => city = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: placeType,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: const [
                    DropdownMenuItem(value: 'theatre', child: Text('🎬 Theatre')),
                    DropdownMenuItem(value: 'temple', child: Text('🛕 Temple')),
                    DropdownMenuItem(value: 'food', child: Text('🍽 Food Place')),
                    DropdownMenuItem(value: 'beautiful', child: Text('🌄 Beautiful Place')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => placeType = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Place Name *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: areaCtrl,
                  decoration: const InputDecoration(labelText: 'Area / Road / Landmark *'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: groupName,
                  decoration: const InputDecoration(labelText: 'Sub-group'),
                  items: groups.map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => groupName = v);
                  },
                ),
                if (placeType == 'theatre') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: screensCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Number of Screens'),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: 'Short Note (optional)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty || areaCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    ),
  );

  if (saved == true && nameCtrl.text.trim().isNotEmpty && areaCtrl.text.trim().isNotEmpty) {
    final count = placeType == 'theatre' ? (int.tryParse(screensCtrl.text.trim()) ?? 1).clamp(1, 30) : 1;
    await controller.addPlace(
      name: nameCtrl.text.trim(),
      area: areaCtrl.text.trim(),
      city: city,
      placeType: placeType,
      groupName: groupName,
      screenCount: count,
      note: noteCtrl.text.trim(),
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added ${nameCtrl.text.trim()} in $city')),
      );
    }
  }

  nameCtrl.dispose();
  areaCtrl.dispose();
  screensCtrl.dispose();
  noteCtrl.dispose();
}
