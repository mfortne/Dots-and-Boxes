import 'dart:convert';
import 'dart:ui';

import 'package:shared_preferences/shared_preferences.dart';

import '../logic/game_engine.dart';
import '../models/game_models.dart';

class GamePreferences {
  final GameMode mode;
  final AiDifficulty difficulty;
  final StartingPlayer startingPlayer;
  final String presetLabel;
  final String player1Name;
  final int player1ColorValue;
  final String player2Name;
  final int player2ColorValue;

  const GamePreferences({
    this.mode = GameMode.vsComputer,
    this.difficulty = AiDifficulty.medium,
    this.startingPlayer = StartingPlayer.player1,
    this.presetLabel = '5 × 5',
    this.player1Name = 'Player 1',
    this.player1ColorValue = 0xFF2563EB,
    this.player2Name = 'Computer',
    this.player2ColorValue = 0xFFDC2626,
  });

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'difficulty': difficulty.name,
        'startingPlayer': startingPlayer.name,
        'presetLabel': presetLabel,
        'player1Name': player1Name,
        'player1ColorValue': player1ColorValue,
        'player2Name': player2Name,
        'player2ColorValue': player2ColorValue,
      };

  factory GamePreferences.fromJson(Map<String, dynamic> json) {
    return GamePreferences(
      mode: GameMode.values.firstWhere(
        (m) => m.name == json['mode'],
        orElse: () => GameMode.vsComputer,
      ),
      difficulty: AiDifficulty.values.firstWhere(
        (d) => d.name == json['difficulty'],
        orElse: () => AiDifficulty.medium,
      ),
      startingPlayer: StartingPlayer.values.firstWhere(
        (s) => s.name == json['startingPlayer'],
        orElse: () => StartingPlayer.player1,
      ),
      presetLabel: json['presetLabel'] as String? ?? '5 × 5',
      player1Name: json['player1Name'] as String? ?? 'Player 1',
      player1ColorValue: json['player1ColorValue'] as int? ?? 0xFF2563EB,
      player2Name: json['player2Name'] as String? ?? 'Computer',
      player2ColorValue: json['player2ColorValue'] as int? ?? 0xFFDC2626,
    );
  }
}

class SavedGame {
  final GameMode mode;
  final AiDifficulty difficulty;
  final StartingPlayer startingPlayer;
  final BoardPreset preset;
  final PlayerConfig player1;
  final PlayerConfig player2;
  final GameEngine engine;

  const SavedGame({
    required this.mode,
    required this.difficulty,
    required this.startingPlayer,
    required this.preset,
    required this.player1,
    required this.player2,
    required this.engine,
  });

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'difficulty': difficulty.name,
        'startingPlayer': startingPlayer.name,
        'presetLabel': preset.label,
        'player1Name': player1.displayName,
        'player1ColorValue': player1.color.toARGB32(),
        'player2Name': player2.displayName,
        'player2ColorValue': player2.color.toARGB32(),
        'engine': engine.toJson(),
      };

  static SavedGame? fromJson(Map<String, dynamic> json) {
    try {
      final presetLabel = json['presetLabel'] as String? ?? '5 × 5';
      final preset = boardPresets.firstWhere(
        (p) => p.label == presetLabel,
        orElse: () => boardPresets.first,
      );
      final engineJson = json['engine'] as Map<String, dynamic>;
      final engine = GameEngine.fromJson(engineJson);
      if (engine.isGameOver) return null;

      return SavedGame(
        mode: GameMode.values.firstWhere(
          (m) => m.name == json['mode'],
          orElse: () => GameMode.vsComputer,
        ),
        difficulty: AiDifficulty.values.firstWhere(
          (d) => d.name == json['difficulty'],
          orElse: () => AiDifficulty.medium,
        ),
        startingPlayer: StartingPlayer.values.firstWhere(
          (s) => s.name == json['startingPlayer'],
          orElse: () => StartingPlayer.player1,
        ),
        preset: preset,
        player1: PlayerConfig(
          name: json['player1Name'] as String? ?? 'Player 1',
          color: Color(json['player1ColorValue'] as int? ?? 0xFF2563EB),
        ),
        player2: PlayerConfig(
          name: json['player2Name'] as String? ?? 'Computer',
          color: Color(json['player2ColorValue'] as int? ?? 0xFFDC2626),
        ),
        engine: engine,
      );
    } catch (_) {
      return null;
    }
  }
}

class PreferencesService {
  static const String _prefsKey = 'dots_and_boxes_prefs_v1';
  static const String _savedGameKey = 'dots_and_boxes_saved_game_v1';

  Future<GamePreferences> loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return const GamePreferences();
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return GamePreferences.fromJson(decoded);
    } catch (_) {
      return const GamePreferences();
    }
  }

  Future<void> savePreferences(GamePreferences value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(value.toJson()));
  }

  Future<SavedGame?> loadSavedGame() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_savedGameKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return SavedGame.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveGame(SavedGame game) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_savedGameKey, jsonEncode(game.toJson()));
  }

  Future<void> clearSavedGame() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_savedGameKey);
  }
}
