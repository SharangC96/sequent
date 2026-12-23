import 'package:material_ui/material_ui.dart';

import '../../models/game_config.dart';
import '../../multiplayer/game_controller.dart';
import '../theme.dart';
import 'game_screen.dart';

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key, required this.controller});

  final GameController controller;

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  bool _navigatedToGame = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChange);
  }

  void _handleControllerChange() {
    if (!mounted) return;
    if (widget.controller.state != null && !_navigatedToGame) {
      _navigatedToGame = true;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => GameScreen(controller: widget.controller),
        ),
      );
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final modeLabel = switch (c.mode) {
          GameMode.passAndPlay => 'Pass & Play Lobby',
          GameMode.bluetoothHost => 'Bluetooth Host Lobby',
          GameMode.bluetoothClient => 'Join Bluetooth Game',
        };

        return PopScope(
          onPopInvokedWithResult: (didPop, _) {
            if (didPop && !_navigatedToGame && c.isMultiplayer) {
              c.leaveSession();
            }
          },
          child: Scaffold(
            appBar: AppBar(
              title: Text(modeLabel),
              actions: [
                if (c.mode == GameMode.bluetoothClient)
                  IconButton(
                    tooltip: c.isScanning ? 'Stop scan' : 'Scan nearby',
                    icon: Icon(
                      c.isScanning
                          ? Icons.stop_circle_outlined
                          : Icons.refresh_rounded,
                    ),
                    onPressed: c.isScanning ? c.stopScan : c.scanForDevices,
                  ),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (c.lastError != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: SequentTheme.dangerRed.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: SequentTheme.dangerRed),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: SequentTheme.dangerRed),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            c.lastError!,
                            style: const TextStyle(color: SequentTheme.ivory, fontSize: 13),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: c.clearError,
                        ),
                      ],
                    ),
                  ),

                if (c.statusMessage != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: SequentTheme.feltSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: SequentTheme.feltBorder),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.bluetooth, color: SequentTheme.gold, size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            c.statusMessage!,
                            style: const TextStyle(color: SequentTheme.ivoryDim, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Join Bluetooth device picker
                if (c.mode == GameMode.bluetoothClient && !c.isConnectedToHost) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Paired & Nearby Devices',
                        style: TextStyle(
                          color: SequentTheme.ivory,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: c.isScanning ? c.stopScan : c.scanForDevices,
                        icon: c.isScanning
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.search_rounded, size: 18),
                        label: Text(c.isScanning ? 'Stop' : 'Scan'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (c.discoveredDevices.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: const [
                            Icon(
                              Icons.bluetooth_searching_rounded,
                              color: SequentTheme.ivoryDim,
                              size: 32,
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Tap Scan to discover nearby phones running Sequent host mode, '
                              'or pair devices first in Android Bluetooth settings.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: SequentTheme.ivoryDim, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...c.discoveredDevices.map(
                      (device) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          leading: Icon(
                            device.isPaired
                                ? Icons.bluetooth_connected_rounded
                                : Icons.bluetooth_rounded,
                            color: SequentTheme.gold,
                          ),
                          title: Text(
                            device.name,
                            style: const TextStyle(
                              color: SequentTheme.ivory,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            '${device.address}${device.isPaired ? ' • Paired' : ''}',
                            style: const TextStyle(
                              color: SequentTheme.ivoryDim,
                              fontSize: 12,
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => c.connectToHostDevice(device),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                ],

                // Team & player count configuration (Host or Pass & Play)
                if (c.mode != GameMode.bluetoothClient)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Match Settings',
                            style: TextStyle(
                              color: SequentTheme.ivory,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              const Text(
                                'Teams:',
                                style: TextStyle(color: SequentTheme.ivoryDim),
                              ),
                              const SizedBox(width: 12),
                              ChoiceChip(
                                label: const Text('2 Teams (2 to win)'),
                                selected: c.teamCount == 2,
                                onSelected: (_) => c.setTeamCount(2),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: const Text('3 Teams (1 to win)'),
                                selected: c.teamCount == 3,
                                onSelected: (_) => c.setTeamCount(3),
                              ),
                            ],
                          ),
                          if (c.mode == GameMode.passAndPlay) ...[
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Text(
                                  'Players: ${c.lobbyPlayers.length}',
                                  style: const TextStyle(
                                    color: SequentTheme.ivory,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Expanded(
                                  child: Slider(
                                    min: 2,
                                    max: 12,
                                    divisions: 10,
                                    value: c.lobbyPlayers.length.toDouble(),
                                    activeColor: SequentTheme.gold,
                                    onChanged: (v) =>
                                        c.setPassAndPlayPlayerCount(v.round()),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              'Hand size: ${GameConfig.handSizeForPlayerCount(c.lobbyPlayers.length)} cards each',
                              style: const TextStyle(
                                color: SequentTheme.ivoryDim,
                                fontSize: 12,
                              ),
                            ),
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                'Privacy curtain between turns',
                                style: TextStyle(
                                  color: SequentTheme.ivory,
                                  fontSize: 13.5,
                                ),
                              ),
                              subtitle: const Text(
                                'Hides previous hand & board outlines on handoff',
                                style: TextStyle(
                                  color: SequentTheme.ivoryDim,
                                  fontSize: 11.5,
                                ),
                              ),
                              activeThumbColor: SequentTheme.gold,
                              value: c.privacyCurtainEnabled,
                              onChanged: c.setPrivacyCurtainEnabled,
                            ),
                          ],
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'No wild Jack sequence win',
                              style: TextStyle(
                                color: SequentTheme.ivory,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: const Text(
                              'Wild Jacks cannot complete a 5-in-a-row sequence',
                              style: TextStyle(
                                color: SequentTheme.ivoryDim,
                                fontSize: 11.5,
                              ),
                            ),
                            activeThumbColor: SequentTheme.gold,
                            value: c.assistDefaults
                                .disallowWildJackSequenceCompletion,
                            onChanged: (v) => c.updateAssistDefaults(
                              c.assistDefaults.copyWith(
                                disallowWildJackSequenceCompletion: v,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                const SizedBox(height: 14),

                // Players roster
                Text(
                  'Players (${c.lobbyPlayers.length})',
                  style: const TextStyle(
                    color: SequentTheme.ivory,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                ...List.generate(c.lobbyPlayers.length, (i) {
                  final p = c.lobbyPlayers[i];
                  final tColor = SequentTheme.teamColor(p.team);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: tColor,
                        child: Text(
                          p.name.isNotEmpty ? p.name[0].toUpperCase() : '?',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      title: Text(
                        p.name + (p.isHost ? ' (Host)' : ''),
                        style: const TextStyle(
                          color: SequentTheme.ivory,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        'Team ${p.team.label}',
                        style: TextStyle(
                          color: SequentTheme.teamLightColor(p.team),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: c.mode == GameMode.passAndPlay
                          ? IconButton(
                              tooltip: 'Rename',
                              icon: const Icon(Icons.edit_rounded, size: 18),
                              onPressed: () => _renameDialog(i, p.name),
                            )
                          : null,
                    ),
                  );
                }),

                const SizedBox(height: 20),

                if (c.mode != GameMode.bluetoothClient)
                  FilledButton.icon(
                    onPressed: c.lobbyPlayers.length >= 2
                        ? () {
                            if (c.startGame() && !_navigatedToGame) {
                              _navigatedToGame = true;
                              Navigator.of(context).pushReplacement(
                                MaterialPageRoute<void>(
                                  builder: (_) => GameScreen(controller: c),
                                ),
                              );
                            }
                          }
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: SequentTheme.gold,
                      foregroundColor: Colors.black,
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Start Sequent Game'),
                  )
                else if (c.isConnectedToHost)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Center(
                      child: Text(
                        'Waiting for host to start the game...',
                        style: TextStyle(
                          color: SequentTheme.goldLight,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _renameDialog(int index, String currentName) async {
    final textCtrl = TextEditingController(text: currentName);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: SequentTheme.felt,
        title: const Text('Rename Player', style: TextStyle(color: SequentTheme.ivory)),
        content: TextField(
          controller: textCtrl,
          autofocus: true,
          style: const TextStyle(color: SequentTheme.ivory),
          decoration: const InputDecoration(hintText: 'Enter player name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(textCtrl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    textCtrl.dispose();
    if (result != null) {
      widget.controller.renameLobbyPlayer(index, result);
    }
  }
}
