import 'package:material_ui/material_ui.dart';

import '../../models/game_config.dart';
import '../theme.dart';

/// Hides the active player's hand & board outlines in Pass & Play mode
/// so players can hand the phone around without peeking.
class PrivacyCurtain extends StatelessWidget {
  const PrivacyCurtain({
    super.key,
    required this.player,
    required this.onReveal,
  });

  final PlayerProfile player;
  final VoidCallback onReveal;

  @override
  Widget build(BuildContext context) {
    final teamColor = SequentTheme.teamColor(player.team);
    return Container(
      color: SequentTheme.feltDark.withValues(alpha: 0.96),
      width: double.infinity,
      height: double.infinity,
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: teamColor.withValues(alpha: 0.18),
              border: Border.all(color: teamColor, width: 3),
            ),
            child: Icon(
              Icons.visibility_off_rounded,
              color: teamColor,
              size: 34,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Pass the phone to',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: SequentTheme.ivoryDim,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            player.name,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: SequentTheme.ivory,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: teamColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: teamColor),
            ),
            child: Text(
              'Team ${player.team.label}',
              style: TextStyle(
                color: SequentTheme.teamLightColor(player.team),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: onReveal,
            style: FilledButton.styleFrom(backgroundColor: teamColor),
            icon: const Icon(Icons.visibility_rounded),
            label: const Text('Reveal My Hand & Outlines'),
          ),
        ],
      ),
    );
  }
}
