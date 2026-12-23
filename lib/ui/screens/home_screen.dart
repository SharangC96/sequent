import 'package:material_ui/material_ui.dart';

import '../../multiplayer/game_controller.dart';
import '../theme.dart';
import '../widgets/rules_sheet.dart';
import 'lobby_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.controller.localName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _openLobby() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LobbyScreen(controller: widget.controller),
      ),
    );
  }

  void _showRules() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const RulesSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final assist = c.assistDefaults;
        return Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF153B2E),
                  SequentTheme.feltDark,
                  Color(0xFF071611),
                ],
              ),
            ),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Emblem + title
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _miniChipDot(const Color(0xFF10B981)),
                            const SizedBox(width: 6),
                            _miniChipDot(const Color(0xFF2563EB)),
                            const SizedBox(width: 6),
                            _miniChipDot(const Color(0xFFDC2626)),
                            const SizedBox(width: 6),
                            _miniChipDot(SequentTheme.gold),
                            const SizedBox(width: 6),
                            _miniChipDot(const Color(0xFF10B981)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'SEQUENT',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: SequentTheme.ivory,
                            fontSize: 42,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 6,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Five in a row • Offline Bluetooth & Pass & Play',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: SequentTheme.ivoryDim,
                            fontSize: 13.5,
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 26),

                        // Player name card
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: TextField(
                              controller: _nameController,
                              style: const TextStyle(color: SequentTheme.ivory),
                              decoration: InputDecoration(
                                labelText: 'Your display name',
                                labelStyle: const TextStyle(
                                  color: SequentTheme.ivoryDim,
                                ),
                                prefixIcon: const Icon(
                                  Icons.person_outline_rounded,
                                  color: SequentTheme.gold,
                                ),
                                filled: true,
                                fillColor: SequentTheme.feltDark,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              onChanged: c.setLocalName,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Primary actions
                        FilledButton.icon(
                          onPressed: () {
                            c.setLocalName(_nameController.text);
                            c.startBluetoothHost(hostName: _nameController.text);
                            _openLobby();
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.black,
                          ),
                          icon: const Icon(Icons.bluetooth_audio_rounded),
                          label: const Text('Host Bluetooth Game'),
                        ),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          onPressed: () {
                            c.setLocalName(_nameController.text);
                            c.prepareBluetoothJoin(playerName: _nameController.text);
                            _openLobby();
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF2563EB),
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.bluetooth_searching_rounded),
                          label: const Text('Join Bluetooth Game'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () {
                            c.setLocalName(_nameController.text);
                            c.preparePassAndPlay(playerCount: 2);
                            _openLobby();
                          },
                          icon: const Icon(Icons.groups_rounded, color: SequentTheme.gold),
                          label: const Text('Pass & Play (1 Device, 2–12 Players)'),
                        ),
                        const SizedBox(height: 18),

                        // Smart Assists defaults card
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    Icon(
                                      Icons.auto_fix_high_rounded,
                                      color: SequentTheme.gold,
                                      size: 18,
                                    ),
                                    SizedBox(width: 8),
                                    Text(
                                      'Smart Assist Features',
                                      style: TextStyle(
                                        color: SequentTheme.ivory,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                _assistSwitch(
                                  title: 'Outline playable cards on board',
                                  subtitle: 'Highlights spaces matching your hand',
                                  value: assist.outlineHandCards,
                                  onChanged: (v) => c.updateAssistDefaults(
                                    assist.copyWith(outlineHandCards: v),
                                  ),
                                ),
                                _assistSwitch(
                                  title: 'Highlight dead cards in hand',
                                  subtitle: 'Flags occupied pairs with DEAD badge',
                                  value: assist.highlightDeadCards,
                                  onChanged: (v) => c.updateAssistDefaults(
                                    assist.copyWith(highlightDeadCards: v),
                                  ),
                                ),
                                _assistSwitch(
                                  title: 'Keep draw pile clean',
                                  subtitle: 'Auto-removes dead cards before drawing',
                                  value: assist.autoCleanDrawPile,
                                  onChanged: (v) => c.updateAssistDefaults(
                                    assist.copyWith(autoCleanDrawPile: v),
                                  ),
                                ),
                                _assistSwitch(
                                  title: 'No wild Jack sequence win',
                                  subtitle:
                                      'Wild Jacks cannot complete a 5-in-a-row',
                                  value: assist.disallowWildJackSequenceCompletion,
                                  onChanged: (v) => c.updateAssistDefaults(
                                    assist.copyWith(
                                      disallowWildJackSequenceCompletion: v,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        TextButton.icon(
                          onPressed: _showRules,
                          icon: const Icon(
                            Icons.menu_book_rounded,
                            color: SequentTheme.goldLight,
                          ),
                          label: const Text(
                            'How to Play & Bluetooth Tips',
                            style: TextStyle(color: SequentTheme.goldLight),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _miniChipDot(Color color) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 1.4),
      ),
    );
  }

  Widget _assistSwitch({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile.adaptive(
      dense: true,
      contentPadding: const EdgeInsets.only(right: 6),
      title: Text(
        title,
        style: const TextStyle(
          color: SequentTheme.ivory,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: SequentTheme.ivoryDim, fontSize: 11.5),
      ),
      activeThumbColor: SequentTheme.gold,
      value: value,
      onChanged: onChanged,
    );
  }
}
