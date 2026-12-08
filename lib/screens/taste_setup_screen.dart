import 'package:flutter/material.dart';

import '../widgets/spotify_ui.dart';

class TasteSetupScreen extends StatefulWidget {
  const TasteSetupScreen({super.key, this.finishToHome = false});

  final bool finishToHome;

  @override
  State<TasteSetupScreen> createState() => _TasteSetupScreenState();
}

class _TasteSetupScreenState extends State<TasteSetupScreen> {
  int step = 0;
  final selected = <String>{};

  static const artists = [
    'Taylor Swift',
    'The Weeknd',
    'Drake',
    'Billie Eilish',
    'Ed Sheeran',
    'Ariana Grande',
    'Kendrick Lamar',
    'Dua Lipa',
    'Coldplay',
    'Adele',
    'Arijit Singh',
    'Bad Bunny',
  ];

  static const podcasts = [
    'Music stories',
    'Comedy',
    'News',
    'Culture',
    'Technology',
    'True crime',
    'Wellness',
    'Sports',
  ];

  static const palette = [
    Color(0xff34545c),
    Color(0xff49365f),
    Color(0xff73434c),
    Color(0xff32583f),
    Color(0xff60502f),
    Color(0xff3c4a6a),
  ];

  @override
  Widget build(BuildContext context) {
    final choices = step == 0 ? artists : podcasts;
    return Scaffold(
      backgroundColor: spotifyBlack,
      appBar: AppBar(
        backgroundColor: spotifyBlack,
        leading: IconButton(
          onPressed: () =>
              step == 0 ? Navigator.pop(context) : setState(() => step = 0),
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(
          step == 0 ? 'Choose artists' : 'Choose podcasts',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: Text(
              step == 0
                  ? 'Pick a few artists you love. We’ll use them to shape your music picks.'
                  : 'Choose a few topics and we’ll find podcasts you might enjoy.',
              style: const TextStyle(color: spotifyMuted, height: 1.5),
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: choices.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.2,
              ),
              itemBuilder: (context, i) {
                final label = choices[i];
                final isSelected = selected.contains(label);
                final color = palette[i % palette.length];
                return InkWell(
                  onTap: () => setState(
                    () => isSelected
                        ? selected.remove(label)
                        : selected.add(label),
                  ),
                  borderRadius: BorderRadius.circular(7),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [color, const Color(0xff171717)],
                          ),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        alignment: Alignment.bottomLeft,
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          label,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 9,
                        top: 9,
                        child: Icon(
                          isSelected
                              ? Icons.check_circle
                              : Icons.circle_outlined,
                          color: isSelected ? spotifyGreen : Colors.white70,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
            child: FilledButton(
              onPressed: () {
                if (step == 0) {
                  setState(() => step = 1);
                } else if (widget.finishToHome) {
                  Navigator.popUntil(context, (route) => route.isFirst);
                } else {
                  Navigator.pop(context);
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: spotifyGreen,
                foregroundColor: spotifyBlack,
                minimumSize: const Size(140, 48),
              ),
              child: Text(
                step == 0 ? 'Continue' : 'Done',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
