import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Compact modal guide covering Sequence rules, smart assists, and Bluetooth play.
class RulesSheet extends StatelessWidget {
  const RulesSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: SequentTheme.felt,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      child: SingleChildScrollView(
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
            Text(
              'How to Play Sequent',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: SequentTheme.ivory,
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 14),
            _section(
              Icons.grid_4x4_rounded,
              'Goal',
              'Connect 5 matching chips in a row (horizontal, vertical, or diagonal). '
                  '2-player / 2-team games need 2 sequences (sharing at most 1 overlapping chip). '
                  '3-player / 3-team games win with 1 sequence.',
            ),
            _section(
              Icons.style_rounded,
              'Turns & Special Cards',
              '• All 4 corners are FREE / wild for every team.\n'
                  '• Two-Eyed Jacks (J♣, J♦) are WILD — place a chip on any open space.\n'
                  '• One-Eyed Jacks (J♠, J♥) REMOVE an opponent chip (except locked sequence chips).\n'
                  '• Dead cards (both matching spaces occupied) can be discarded for a new draw without losing your turn.',
            ),
            _section(
              Icons.auto_fix_high_rounded,
              'Built-in Smart Assists & House Rules',
              '1. Board Outlines: Open spaces matching cards in your hand glow in your team color on your turn.\n'
                  '2. Dead Card Highlight: Unplayable cards in your hand show a red DEAD badge with one-tap Discard & Draw.\n'
                  '3. Clean Draw Pile: Cards whose both spaces are occupied are automatically pruned from the draw pile so you never waste a draw.\n'
                  '4. Last Move Highlight & Ledger: A 5-second running light traces the latest move on the board, and recent moves stay listed underneath.\n'
                  '5. Optional House Rule: Toggle "No wild Jack sequence win" to block Two-Eyed Jacks from completing a 5-in-a-row sequence.',
            ),
            _section(
              Icons.bluetooth_rounded,
              'Offline Bluetooth Play',
              'One player hosts a game and shares the lobby. Friends connect locally over Bluetooth Classic (RFCOMM) — no internet or Google Play Services required. '
                  'Tip: Bluetooth Classic works best with up to 7 connected phones; use Pass & Play for larger groups up to 12 players.',
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(IconData icon, String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: SequentTheme.feltDark,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: SequentTheme.feltBorder),
            ),
            child: Icon(icon, color: SequentTheme.gold, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: SequentTheme.ivory,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: const TextStyle(
                    color: SequentTheme.ivoryDim,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
