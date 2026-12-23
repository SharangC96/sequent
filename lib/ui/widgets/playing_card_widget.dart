import 'package:material_ui/material_ui.dart';

import '../../models/card.dart';
import '../theme.dart';

/// Playing card widget for the player's hand tray.
///
/// Surfaces Assist #2 (DEAD badge + amber/red dashed tint) and Jack action badges.
class PlayingCardWidget extends StatelessWidget {
  const PlayingCardWidget({
    super.key,
    required this.card,
    this.isSelected = false,
    this.isDead = false,
    this.onTap,
    this.enabled = true,
  });

  final PlayingCard card;
  final bool isSelected;
  final bool isDead;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final suitColor =
        card.suit.isRed ? SequentTheme.suitRed : SequentTheme.suitBlack;

    final borderColor = isSelected
        ? SequentTheme.gold
        : isDead
            ? SequentTheme.dangerRed
            : Colors.black.withValues(alpha: 0.22);

    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        width: 66,
        height: 96,
        transform: Matrix4.translationValues(0, isSelected ? -10 : 0, 0),
        decoration: BoxDecoration(
          color: isDead ? const Color(0xFFF6E7E7) : SequentTheme.ivory,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: borderColor,
            width: isSelected ? 3 : (isDead ? 2.2 : 1.2),
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? SequentTheme.gold.withValues(alpha: 0.45)
                  : Colors.black.withValues(alpha: 0.35),
              blurRadius: isSelected ? 12 : 4,
              offset: Offset(0, isSelected ? 6 : 2),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Top-left rank + suit
            Positioned(
              top: 4,
              left: 5,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    card.rank.label,
                    style: TextStyle(
                      color: suitColor.withValues(alpha: isDead ? 0.65 : 1),
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      height: 1.0,
                    ),
                  ),
                  Text(
                    card.suit.symbol,
                    style: TextStyle(
                      color: suitColor.withValues(alpha: isDead ? 0.65 : 1),
                      fontSize: 11,
                      height: 1.0,
                    ),
                  ),
                ],
              ),
            ),
            // Center symbol
            Center(
              child: Text(
                card.isJack ? (card.isTwoEyedJack ? '★' : '✕') : card.suit.symbol,
                style: TextStyle(
                  color: card.isJack
                      ? (card.isTwoEyedJack
                          ? const Color(0xFF059669)
                          : SequentTheme.dangerRed)
                      : suitColor.withValues(alpha: isDead ? 0.5 : 0.92),
                  fontSize: card.isJack ? 24 : 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            // Bottom-right rank
            Positioned(
              bottom: 4,
              right: 5,
              child: Text(
                card.rank.label,
                style: TextStyle(
                  color: suitColor.withValues(alpha: isDead ? 0.65 : 1),
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  height: 1.0,
                ),
              ),
            ),
            // Jack role pill
            if (card.isJack)
              Positioned(
                bottom: 4,
                left: 4,
                right: 22,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  decoration: BoxDecoration(
                    color: card.isTwoEyedJack
                        ? const Color(0xFF059669)
                        : SequentTheme.dangerRed,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    card.isTwoEyedJack ? 'WILD' : 'CUT',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 7.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),
            // Assist #2: DEAD card badge
            if (isDead)
              Positioned(
                top: 4,
                right: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: BoxDecoration(
                    color: SequentTheme.dangerRed,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'DEAD',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 7,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
