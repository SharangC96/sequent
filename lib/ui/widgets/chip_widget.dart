import 'package:material_ui/material_ui.dart';

import '../../models/card.dart';
import '../../models/game_config.dart';
import '../theme.dart';

/// Solid glossy 3D poker chip placed on a board space.
///
/// Renders the card's rank and suit in crisp high-contrast white directly on
/// top of the solid chip so the underlying card stays easy to read without
/// losing the classic tabletop coin look.
class ChipWidget extends StatelessWidget {
  const ChipWidget({
    super.key,
    required this.team,
    this.card,
    this.isLocked = false,
    this.isLastMove = false,
    this.isRemovableTarget = false,
  });

  final TeamId team;
  final PlayingCard? card;
  final bool isLocked;
  final bool isLastMove;
  final bool isRemovableTarget;

  @override
  Widget build(BuildContext context) {
    final base = SequentTheme.teamColor(team);
    final dark = SequentTheme.teamDarkColor(team);
    final light = SequentTheme.teamLightColor(team);

    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              center: const Alignment(-0.3, -0.35),
              radius: 0.92,
              colors: [light, base, dark],
            ),
            border: Border.all(
              color: isLocked
                  ? SequentTheme.goldLight
                  : (isRemovableTarget
                      ? Colors.white
                      : (isLastMove ? Colors.white : dark)),
              width: isLocked ? 2.1 : (isRemovableTarget ? 2.0 : 1.2),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 3,
                offset: const Offset(0, 1.5),
              ),
              if (isLocked)
                BoxShadow(
                  color: SequentTheme.gold.withValues(alpha: 0.78),
                  blurRadius: 6,
                ),
            ],
          ),
          child: Container(
            margin: const EdgeInsets.all(2.2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: isLocked ? 0.7 : 0.35),
                width: 0.85,
              ),
            ),
            child: card == null
                ? null
                : Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.5),
                        child: Text(
                          card!.display,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.3,
                            height: 1.0,
                            shadows: [
                              Shadow(
                                color: Color(0xCC000000),
                                blurRadius: 2.5,
                                offset: Offset(0, 0.8),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
        if (isLocked)
          Positioned(
            top: -2.2,
            right: -2.2,
            child: Container(
              width: 11.5,
              height: 11.5,
              decoration: BoxDecoration(
                color: SequentTheme.gold,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 0.8),
              ),
              child: const Icon(
                Icons.star_rounded,
                color: Color(0xFF3B2400),
                size: 8.5,
              ),
            ),
          )
        else if (isRemovableTarget)
          Positioned(
            top: -2.2,
            right: -2.2,
            child: Container(
              width: 12.5,
              height: 12.5,
              decoration: BoxDecoration(
                color: SequentTheme.dangerRed,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 0.9),
              ),
              child: const Icon(
                Icons.close_rounded,
                color: Colors.white,
                size: 9.5,
              ),
            ),
          ),
      ],
    );
  }
}
