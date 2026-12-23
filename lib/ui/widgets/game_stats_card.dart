import 'package:material_ui/material_ui.dart';

import '../../models/game_state.dart';
import '../theme.dart';

/// Formats turn timing durations cleanly (e.g. `4.2s`, `18.5s`, `1m 05s`).
String formatTurnDuration(Duration duration) {
  final totalMs = duration.inMilliseconds;
  if (totalMs < 0) return '0.0s';
  if (totalMs < 60000) {
    final seconds = totalMs / 1000.0;
    return '${seconds.toStringAsFixed(1)}s';
  }
  final totalSeconds = (totalMs / 1000.0).round();
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  final paddedSec = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    final paddedMin = minutes.toString().padLeft(2, '0');
    return '${hours}h ${paddedMin}m';
  }
  return '${minutes}m ${paddedSec}s';
}

/// Compact per-player stats table (Jacks played, total time, avg time/turn)
/// shown when the game finishes.
class GameStatsCard extends StatelessWidget {
  const GameStatsCard({super.key, required this.state});

  final GameState state;

  @override
  Widget build(BuildContext context) {
    final players = state.config.players;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: SequentTheme.feltDark.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: SequentTheme.feltBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.timer_outlined, color: SequentTheme.gold, size: 15),
              SizedBox(width: 6),
              Text(
                'PLAYER STATS',
                style: TextStyle(
                  color: SequentTheme.goldLight,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Row(
            children: [
              Expanded(
                child: Text(
                  'PLAYER',
                  style: TextStyle(
                    color: SequentTheme.ivoryDim,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              SizedBox(
                width: 42,
                child: Text(
                  'JACKS',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: SequentTheme.ivoryDim,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              SizedBox(width: 8),
              SizedBox(
                width: 56,
                child: Text(
                  'TOTAL',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: SequentTheme.ivoryDim,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              SizedBox(width: 8),
              SizedBox(
                width: 48,
                child: Text(
                  'AVG',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: SequentTheme.ivoryDim,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          const Divider(height: 1, color: SequentTheme.feltBorder),
          ...players.map((player) {
            final stats = state.statsForPlayer(player.id);
            final teamColor = SequentTheme.teamColor(player.team);
            final totalLabel = stats.turnsTaken == 0
                ? '—'
                : formatTurnDuration(stats.totalDuration);
            final avgLabel = stats.turnsTaken == 0
                ? '—'
                : formatTurnDuration(stats.averageDuration);
            final turnsLabel =
                stats.turnsTaken == 1 ? '1 turn' : '${stats.turnsTaken} turns';

            return Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Row(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: teamColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          player.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SequentTheme.ivory,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          turnsLabel,
                          style: const TextStyle(
                            color: SequentTheme.ivoryDim,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 42,
                    child: Text(
                      '${stats.jacksPlayed}',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: SequentTheme.ivory,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 56,
                    child: Text(
                      totalLabel,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: SequentTheme.ivory,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 48,
                    child: Text(
                      avgLabel,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: SequentTheme.goldLight,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
