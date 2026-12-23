import 'package:material_ui/material_ui.dart';

import '../../models/card.dart';
import '../theme.dart';

/// Modal sheet showing cards proactively pruned from the draw pile (Assist #3).
class CleanedPileSheet extends StatelessWidget {
  const CleanedPileSheet({
    super.key,
    required this.cleanedCards,
    required this.autoCleanEnabled,
  });

  final List<PlayingCard> cleanedCards;
  final bool autoCleanEnabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: SequentTheme.felt,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: SequentTheme.feltBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.cleaning_services_rounded, color: SequentTheme.gold),
              const SizedBox(width: 10),
              Text(
                'Cleaned Dead Cards (${cleanedCards.length})',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: SequentTheme.ivory,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            autoCleanEnabled
                ? 'Whenever both matching spaces on the board are occupied, Sequent automatically removes those cards from the draw pile so nobody wastes a draw.'
                : 'Auto-clean draw pile is currently OFF. Cards shown here were discarded manually as dead cards.',
            style: const TextStyle(color: SequentTheme.ivoryDim, fontSize: 13),
          ),
          const SizedBox(height: 16),
          if (cleanedCards.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: SequentTheme.feltDark,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: SequentTheme.feltBorder),
              ),
              child: const Text(
                'Draw pile is spotless — no dead cards removed yet.',
                textAlign: TextAlign.center,
                style: TextStyle(color: SequentTheme.ivoryDim),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: cleanedCards.map((card) {
                    final color = card.suit.isRed
                        ? SequentTheme.suitRed
                        : SequentTheme.suitBlack;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: SequentTheme.ivoryDim,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: SequentTheme.deadAmber),
                      ),
                      child: Text(
                        card.display,
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
