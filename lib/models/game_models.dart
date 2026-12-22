import 'dart:ui';

enum GameMode { vsComputer, twoPlayer }

enum AiDifficulty { easy, medium, hard }

enum StartingPlayer { player1, player2, random, alternate }

extension StartingPlayerLabel on StartingPlayer {
  String get label {
    switch (this) {
      case StartingPlayer.player1:
        return 'P1 First';
      case StartingPlayer.player2:
        return 'P2 First';
      case StartingPlayer.random:
        return 'Random';
      case StartingPlayer.alternate:
        return 'Alternate';
    }
  }
}

extension AiDifficultyLabel on AiDifficulty {
  String get label {
    switch (this) {
      case AiDifficulty.easy:
        return 'Easy';
      case AiDifficulty.medium:
        return 'Medium';
      case AiDifficulty.hard:
        return 'Hard';
    }
  }

  String get description {
    switch (this) {
      case AiDifficulty.easy:
        return 'Relaxed & random moves';
      case AiDifficulty.medium:
        return 'Avoids easy giveaways';
      case AiDifficulty.hard:
        return 'Minimizes opponent chains';
    }
  }
}

class BoardPreset {
  final String label;
  final int rows; // number of boxes vertically
  final int cols; // number of boxes horizontally
  final bool isPortrait;

  const BoardPreset({
    required this.label,
    required this.rows,
    required this.cols,
    this.isPortrait = false,
  });

  int get totalBoxes => rows * cols;
}

const List<BoardPreset> boardPresets = [
  BoardPreset(label: '5 × 5', rows: 5, cols: 5),
  BoardPreset(label: '10 × 10', rows: 10, cols: 10),
  BoardPreset(label: '20 × 20', rows: 20, cols: 20),
  BoardPreset(label: '5 × 8 Portrait', rows: 8, cols: 5, isPortrait: true),
  BoardPreset(label: '7 × 10 Portrait', rows: 10, cols: 7, isPortrait: true),
];

const List<Color> playerColorPalette = [
  Color(0xFF2563EB), // Royal Blue
  Color(0xFFDC2626), // Crimson Red
  Color(0xFF059669), // Emerald Green
  Color(0xFFD97706), // Amber Orange
  Color(0xFF7C3AED), // Vivid Purple
  Color(0xFFDB2777), // Rose Pink
  Color(0xFF0891B2), // Cyan Teal
  Color(0xFF4F46E5), // Indigo
];

class PlayerConfig {
  final String name;
  final Color color;

  const PlayerConfig({required this.name, required this.color});

  PlayerConfig copyWith({String? name, Color? color}) {
    return PlayerConfig(
      name: name ?? this.name,
      color: color ?? this.color,
    );
  }

  String get displayName => name.trim().isEmpty ? 'Player' : name.trim();

  String get initials {
    final clean = displayName;
    final parts = clean.split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return clean.substring(0, clean.length >= 2 ? 2 : 1).toUpperCase();
  }
}

class Edge {
  final bool isHorizontal;
  final int row;
  final int col;

  const Edge({
    required this.isHorizontal,
    required this.row,
    required this.col,
  });

  @override
  bool operator ==(Object other) {
    return other is Edge &&
        other.isHorizontal == isHorizontal &&
        other.row == row &&
        other.col == col;
  }

  @override
  int get hashCode => Object.hash(isHorizontal, row, col);

  @override
  String toString() =>
      'Edge(${isHorizontal ? "H" : "V"}, r:$row, c:$col)';
}

class MoveRecord {
  final Edge edge;
  final int player;
  final int previousCurrentPlayer;
  final List<(int, int)> completedBoxes;

  const MoveRecord({
    required this.edge,
    required this.player,
    required this.previousCurrentPlayer,
    required this.completedBoxes,
  });
}

class MatchRecord {
  final String id;
  final DateTime date;
  final String player1Name;
  final int player1Score;
  final int player1ColorValue;
  final String player2Name;
  final int player2Score;
  final int player2ColorValue;
  final String winnerName; // 'Draw' for ties
  final String boardLabel;
  final GameMode mode;
  final AiDifficulty? difficulty;

  const MatchRecord({
    required this.id,
    required this.date,
    required this.player1Name,
    required this.player1Score,
    required this.player1ColorValue,
    required this.player2Name,
    required this.player2Score,
    required this.player2ColorValue,
    required this.winnerName,
    required this.boardLabel,
    required this.mode,
    this.difficulty,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'player1Name': player1Name,
        'player1Score': player1Score,
        'player1ColorValue': player1ColorValue,
        'player2Name': player2Name,
        'player2Score': player2Score,
        'player2ColorValue': player2ColorValue,
        'winnerName': winnerName,
        'boardLabel': boardLabel,
        'mode': mode.name,
        'difficulty': difficulty?.name,
      };

  factory MatchRecord.fromJson(Map<String, dynamic> json) {
    return MatchRecord(
      id: json['id'] as String? ?? '',
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      player1Name: json['player1Name'] as String? ?? 'Player 1',
      player1Score: json['player1Score'] as int? ?? 0,
      player1ColorValue: json['player1ColorValue'] as int? ?? 0xFF2563EB,
      player2Name: json['player2Name'] as String? ?? 'Player 2',
      player2Score: json['player2Score'] as int? ?? 0,
      player2ColorValue: json['player2ColorValue'] as int? ?? 0xFFDC2626,
      winnerName: json['winnerName'] as String? ?? 'Draw',
      boardLabel: json['boardLabel'] as String? ?? '5 × 5',
      mode: GameMode.values.firstWhere(
        (m) => m.name == json['mode'],
        orElse: () => GameMode.twoPlayer,
      ),
      difficulty: json['difficulty'] == null
          ? null
          : AiDifficulty.values.firstWhere(
              (d) => d.name == json['difficulty'],
              orElse: () => AiDifficulty.medium,
            ),
    );
  }
}
