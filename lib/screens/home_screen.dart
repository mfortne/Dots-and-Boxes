import 'package:flutter/material.dart';

import '../models/game_models.dart';
import '../services/preferences_service.dart';
import 'game_screen.dart';
import 'scoreboard_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final PreferencesService _prefs = PreferencesService();

  GameMode _mode = GameMode.vsComputer;
  AiDifficulty _difficulty = AiDifficulty.medium;
  StartingPlayer _startingPlayer = StartingPlayer.player1;
  BoardPreset _selectedPreset = boardPresets.first;
  SavedGame? _savedGame;

  final TextEditingController _p1NameController =
      TextEditingController(text: 'Player 1');
  final TextEditingController _p2NameController =
      TextEditingController(text: 'Computer');

  Color _p1Color = playerColorPalette[0];
  Color _p2Color = playerColorPalette[1];

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    final prefs = await _prefs.loadPreferences();
    final saved = await _prefs.loadSavedGame();
    if (!mounted) return;
    setState(() {
      _mode = prefs.mode;
      _difficulty = prefs.difficulty;
      _startingPlayer = prefs.startingPlayer;
      _selectedPreset = boardPresets.firstWhere(
        (p) => p.label == prefs.presetLabel,
        orElse: () => boardPresets.first,
      );
      _p1NameController.text = prefs.player1Name;
      _p2NameController.text = prefs.player2Name;
      _p1Color = Color(prefs.player1ColorValue);
      _p2Color = Color(prefs.player2ColorValue);
      _savedGame = saved;
    });
  }

  Future<void> _savePreferences() {
    return _prefs.savePreferences(GamePreferences(
      mode: _mode,
      difficulty: _difficulty,
      startingPlayer: _startingPlayer,
      presetLabel: _selectedPreset.label,
      player1Name: _p1NameController.text.trim().isEmpty
          ? 'Player 1'
          : _p1NameController.text.trim(),
      player1ColorValue: _p1Color.toARGB32(),
      player2Name: _p2NameController.text.trim().isEmpty
          ? (_mode == GameMode.vsComputer ? 'Computer' : 'Player 2')
          : _p2NameController.text.trim(),
      player2ColorValue: _p2Color.toARGB32(),
    ));
  }

  @override
  void dispose() {
    _p1NameController.dispose();
    _p2NameController.dispose();
    super.dispose();
  }

  void _onModeChanged(GameMode mode) {
    setState(() {
      _mode = mode;
      if (mode == GameMode.vsComputer && _p2NameController.text.trim() == 'Player 2') {
        _p2NameController.text = 'Computer';
      } else if (mode == GameMode.twoPlayer && _p2NameController.text.trim() == 'Computer') {
        _p2NameController.text = 'Player 2';
      }
    });
  }

  Future<void> _resumeSavedGame() async {
    final saved = _savedGame;
    if (saved == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GameScreen(
          mode: saved.mode,
          difficulty: saved.difficulty,
          startingPlayer: saved.startingPlayer,
          preset: saved.preset,
          player1: saved.player1,
          player2: saved.player2,
          resumedEngine: saved.engine,
        ),
      ),
    );
    _refreshSavedGame();
  }

  Future<void> _refreshSavedGame() async {
    final saved = await _prefs.loadSavedGame();
    if (mounted) setState(() => _savedGame = saved);
  }

  Future<void> _startGame() async {
    await _savePreferences();
    final p1 = PlayerConfig(
      name: _p1NameController.text.trim().isEmpty
          ? 'Player 1'
          : _p1NameController.text.trim(),
      color: _p1Color,
    );
    final p2Default = _mode == GameMode.vsComputer ? 'Computer' : 'Player 2';
    final p2 = PlayerConfig(
      name: _p2NameController.text.trim().isEmpty
          ? p2Default
          : _p2NameController.text.trim(),
      color: _p2Color,
    );

    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GameScreen(
          mode: _mode,
          difficulty: _difficulty,
          startingPlayer: _startingPlayer,
          preset: _selectedPreset,
          player1: p1,
          player2: p2,
        ),
      ),
    );
    _refreshSavedGame();
  }

  Widget _sectionLabel(String text) => Text(
        text,
        style: Theme.of(context)
            .textTheme
            .labelLarge
            ?.copyWith(fontWeight: FontWeight.bold),
      );

  @override
  Widget build(BuildContext context) {
    final saved = _savedGame;
    final p1Card = _PlayerSetupCard(
      label: 'Player 1',
      controller: _p1NameController,
      selectedColor: _p1Color,
      otherColor: _p2Color,
      onColorSelected: (c) => setState(() => _p1Color = c),
    );
    final p2Card = _PlayerSetupCard(
      label: _mode == GameMode.vsComputer ? 'AI (P2)' : 'Player 2',
      controller: _p2NameController,
      selectedColor: _p2Color,
      otherColor: _p1Color,
      onColorSelected: (c) => setState(() => _p2Color = c),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dots & Boxes'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.emoji_events_outlined),
            tooltip: 'Scoreboard & History',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ScoreboardScreen()),
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 600;
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isWide ? 720 : 480),
              child: ListView(
                padding: EdgeInsets.symmetric(
                  horizontal: isWide ? 24 : 12,
                  vertical: 8,
                ),
                children: [
                  if (saved != null) ...[
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      color: Theme.of(context).colorScheme.primaryContainer,
                      child: ListTile(
                        dense: true,
                        leading: const Icon(Icons.play_circle_outline),
                        title: const Text(
                          'Resume Saved Game',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          '${saved.player1.displayName} ${saved.engine.player1Score}–'
                          '${saved.engine.player2Score} ${saved.player2.displayName} • '
                          '${saved.preset.label}',
                        ),
                        trailing: FilledButton(
                          onPressed: _resumeSavedGame,
                          child: const Text('Resume'),
                        ),
                      ),
                    ),
                  ],

                  SegmentedButton<GameMode>(
                    style: SegmentedButton.styleFrom(visualDensity: VisualDensity.compact),
                    segments: const [
                      ButtonSegment(
                        value: GameMode.vsComputer,
                        icon: Icon(Icons.smart_toy_outlined, size: 18),
                        label: Text('1P vs AI'),
                      ),
                      ButtonSegment(
                        value: GameMode.twoPlayer,
                        icon: Icon(Icons.people_outline, size: 18),
                        label: Text('2 Players'),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (set) => _onModeChanged(set.first),
                  ),

                  if (_mode == GameMode.vsComputer) ...[
                    const SizedBox(height: 8),
                    SegmentedButton<AiDifficulty>(
                      style: SegmentedButton.styleFrom(visualDensity: VisualDensity.compact),
                      segments: AiDifficulty.values
                          .map((d) => ButtonSegment(value: d, label: Text(d.label)))
                          .toList(),
                      selected: {_difficulty},
                      onSelectionChanged: (set) =>
                          setState(() => _difficulty = set.first),
                    ),
                  ],

                  const SizedBox(height: 8),
                  _sectionLabel('First Move'),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: StartingPlayer.values
                        .map((s) => ChoiceChip(
                              visualDensity: VisualDensity.compact,
                              label: Text(s.label),
                              selected: _startingPlayer == s,
                              onSelected: (_) => setState(() => _startingPlayer = s),
                            ))
                        .toList(),
                  ),

                  const SizedBox(height: 8),
                  _sectionLabel('Board Size'),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: boardPresets
                        .map((preset) => ChoiceChip(
                              visualDensity: VisualDensity.compact,
                              label: Text(preset.label),
                              avatar: preset.isPortrait
                                  ? const Icon(Icons.stay_current_portrait, size: 14)
                                  : null,
                              selected: preset.label == _selectedPreset.label,
                              onSelected: (_) => setState(() => _selectedPreset = preset),
                            ))
                        .toList(),
                  ),

                  const SizedBox(height: 10),
                  if (isWide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: p1Card),
                        const SizedBox(width: 10),
                        Expanded(child: p2Card),
                      ],
                    )
                  else ...[
                    p1Card,
                    const SizedBox(height: 6),
                    p2Card,
                  ],

                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _startGame,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        'Start Game',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PlayerSetupCard extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final Color selectedColor;
  final Color otherColor;
  final ValueChanged<Color> onColorSelected;

  const _PlayerSetupCard({
    required this.label,
    required this.controller,
    required this.selectedColor,
    required this.otherColor,
    required this.onColorSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              decoration: InputDecoration(
                labelText: label,
                prefixIcon: Icon(Icons.person_outline, color: selectedColor, size: 20),
                border: const OutlineInputBorder(),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: playerColorPalette.map((color) {
                final isSelected = color.toARGB32() == selectedColor.toARGB32();
                final isTaken = color.toARGB32() == otherColor.toARGB32();
                return InkWell(
                  onTap: isTaken ? null : () => onColorSelected(color),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: isTaken ? color.withValues(alpha: 0.25) : color,
                      shape: BoxShape.circle,
                      border: isSelected
                          ? Border.all(
                              color: Theme.of(context).colorScheme.onSurface,
                              width: 2.5,
                            )
                          : null,
                    ),
                    child: isSelected
                        ? const Icon(Icons.check, color: Colors.white, size: 14)
                        : null,
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
