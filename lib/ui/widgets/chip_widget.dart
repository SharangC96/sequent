import 'package:material_ui/material_ui.dart';

import '../../models/game_config.dart';
import '../theme.dart';

/// Glossy poker chip placed on a board space.
class ChipWidget extends StatelessWidget {
  const ChipWidget({
    super.key,
    required this.team,
    this.isLocked = false,
    this.isLastMove = false,
    this.isRemovableTarget = false,
  });

  final TeamId team;
  final bool isLocked;
  final bool isLastMove;
  final bool isRemovableTarget;

  @override
  Widget build(BuildContext context) {
    final base = SequentTheme.teamColor(team);
    final dark = SequentTheme.teamDarkColor(team);
    final light = SequentTheme.teamLightColor(team);

    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.3, -0.35),
          radius: 0.9,
          colors: [light, base, dark],
        ),
        border: Border.all(
          color: isLocked
              ? SequentTheme.goldLight
              : (isRemovableTarget
                  ? Colors.white
                  : (isLastMove ? Colors.white : dark)),
          width: isLocked ? 2.2 : (isRemovableTarget ? 2.0 : 1.3),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.45),
            blurRadius: 3,
            offset: const Offset(0, 1.5),
          ),
          if (isLocked)
            BoxShadow(
              color: SequentTheme.gold.withValues(alpha: 0.75),
              blurRadius: 6,
            ),
        ],
      ),
      child: Center(
        child: Container(
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: isLocked ? 0.85 : 0.45),
              width: 1,
            ),
          ),
          child: isLocked
              ? const Center(
                  child: Icon(
                    Icons.star_rounded,
                    color: SequentTheme.goldLight,
                    size: 11,
                  ),
                )
              : isRemovableTarget
                  ? const Center(
                      child: Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 12,
                      ),
                    )
                  : null,
        ),
      ),
    );
  }
}
