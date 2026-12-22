import '../models/game_models.dart';

class GameEngine {
  final int rows; // number of boxes vertically
  final int cols; // number of boxes horizontally

  /// Owner of each horizontal edge: 0 = unclaimed, 1 = player 1, 2 = player 2
  late List<List<int>> horizontalEdges;

  /// Owner of each vertical edge: 0 = unclaimed, 1 = player 1, 2 = player 2
  late List<List<int>> verticalEdges;

  /// Owner of each box: 0 = unclaimed, 1 = player 1, 2 = player 2
  late List<List<int>> boxes;

  int currentPlayer = 1;
  int player1Score = 0;
  int player2Score = 0;
  int version = 0;
  final List<MoveRecord> history = [];

  GameEngine({required this.rows, required this.cols, int startingPlayer = 1}) {
    reset(startingPlayer: startingPlayer);
  }

  void reset({int startingPlayer = 1}) {
    horizontalEdges = List.generate(rows + 1, (_) => List.filled(cols, 0));
    verticalEdges = List.generate(rows, (_) => List.filled(cols + 1, 0));
    boxes = List.generate(rows, (_) => List.filled(cols, 0));
    currentPlayer = startingPlayer == 2 ? 2 : 1;
    player1Score = 0;
    player2Score = 0;
    history.clear();
    version++;
  }

  int get totalBoxes => rows * cols;
  int get claimedBoxes => player1Score + player2Score;
  bool get isGameOver => claimedBoxes >= totalBoxes;
  bool get canUndo => history.isNotEmpty;
  Edge? get lastEdge => history.isEmpty ? null : history.last.edge;

  int get winner {
    if (!isGameOver) return 0;
    if (player1Score > player2Score) return 1;
    if (player2Score > player1Score) return 2;
    return 0; // draw
  }

  int edgeOwner(Edge edge) {
    if (edge.isHorizontal) {
      return horizontalEdges[edge.row][edge.col];
    }
    return verticalEdges[edge.row][edge.col];
  }

  bool isEdgeClaimed(Edge edge) => edgeOwner(edge) != 0;

  int countBoxSides(int boxRow, int boxCol) {
    int count = 0;
    if (horizontalEdges[boxRow][boxCol] != 0) count++;
    if (horizontalEdges[boxRow + 1][boxCol] != 0) count++;
    if (verticalEdges[boxRow][boxCol] != 0) count++;
    if (verticalEdges[boxRow][boxCol + 1] != 0) count++;
    return count;
  }

  List<Edge> availableEdges() {
    final edges = <Edge>[];
    for (int r = 0; r <= rows; r++) {
      for (int c = 0; c < cols; c++) {
        if (horizontalEdges[r][c] == 0) {
          edges.add(Edge(isHorizontal: true, row: r, col: c));
        }
      }
    }
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c <= cols; c++) {
        if (verticalEdges[r][c] == 0) {
          edges.add(Edge(isHorizontal: false, row: r, col: c));
        }
      }
    }
    return edges;
  }

  List<(int, int)> adjacentBoxes(Edge edge) {
    final result = <(int, int)>[];
    if (edge.isHorizontal) {
      if (edge.row > 0) result.add((edge.row - 1, edge.col));
      if (edge.row < rows) result.add((edge.row, edge.col));
    } else {
      if (edge.col > 0) result.add((edge.row, edge.col - 1));
      if (edge.col < cols) result.add((edge.row, edge.col));
    }
    return result;
  }

  /// Claims [edge] for [currentPlayer]. Returns the number of boxes completed.
  /// Returns -1 if the edge is already claimed or the game is over.
  int claimEdge(Edge edge) {
    if (isGameOver || isEdgeClaimed(edge)) return -1;

    final player = currentPlayer;
    if (edge.isHorizontal) {
      horizontalEdges[edge.row][edge.col] = player;
    } else {
      verticalEdges[edge.row][edge.col] = player;
    }

    final completed = <(int, int)>[];
    for (final (br, bc) in adjacentBoxes(edge)) {
      if (boxes[br][bc] == 0 && countBoxSides(br, bc) == 4) {
        boxes[br][bc] = player;
        completed.add((br, bc));
        if (player == 1) {
          player1Score++;
        } else {
          player2Score++;
        }
      }
    }

    history.add(MoveRecord(
      edge: edge,
      player: player,
      previousCurrentPlayer: currentPlayer,
      completedBoxes: completed,
    ));

    if (completed.isEmpty) {
      currentPlayer = currentPlayer == 1 ? 2 : 1;
    }

    version++;
    return completed.length;
  }

  /// Undoes the most recent move. Returns true if a move was undone.
  bool undo() {
    if (history.isEmpty) return false;
    final last = history.removeLast();

    if (last.edge.isHorizontal) {
      horizontalEdges[last.edge.row][last.edge.col] = 0;
    } else {
      verticalEdges[last.edge.row][last.edge.col] = 0;
    }

    for (final (br, bc) in last.completedBoxes) {
      boxes[br][bc] = 0;
      if (last.player == 1) {
        player1Score--;
      } else {
        player2Score--;
      }
    }

    currentPlayer = last.previousCurrentPlayer;
    version++;
    return true;
  }

  Map<String, dynamic> toJson() => {
        'rows': rows,
        'cols': cols,
        'horizontalEdges': horizontalEdges,
        'verticalEdges': verticalEdges,
        'boxes': boxes,
        'currentPlayer': currentPlayer,
        'player1Score': player1Score,
        'player2Score': player2Score,
      };

  static GameEngine fromJson(Map<String, dynamic> json) {
    final rows = json['rows'] as int;
    final cols = json['cols'] as int;
    final engine = GameEngine(rows: rows, cols: cols);
    final hRaw = json['horizontalEdges'] as List<dynamic>;
    final vRaw = json['verticalEdges'] as List<dynamic>;
    final bRaw = json['boxes'] as List<dynamic>;

    for (int r = 0; r <= rows; r++) {
      final rowList = hRaw[r] as List<dynamic>;
      for (int c = 0; c < cols; c++) {
        engine.horizontalEdges[r][c] = rowList[c] as int;
      }
    }
    for (int r = 0; r < rows; r++) {
      final rowList = vRaw[r] as List<dynamic>;
      for (int c = 0; c <= cols; c++) {
        engine.verticalEdges[r][c] = rowList[c] as int;
      }
    }
    for (int r = 0; r < rows; r++) {
      final rowList = bRaw[r] as List<dynamic>;
      for (int c = 0; c < cols; c++) {
        engine.boxes[r][c] = rowList[c] as int;
      }
    }
    engine.currentPlayer = json['currentPlayer'] as int? ?? 1;
    engine.player1Score = json['player1Score'] as int? ?? 0;
    engine.player2Score = json['player2Score'] as int? ?? 0;
    engine.version++;
    return engine;
  }

  GameEngine clone() {
    final copy = GameEngine(rows: rows, cols: cols);
    for (int r = 0; r <= rows; r++) {
      for (int c = 0; c < cols; c++) {
        copy.horizontalEdges[r][c] = horizontalEdges[r][c];
      }
    }
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c <= cols; c++) {
        copy.verticalEdges[r][c] = verticalEdges[r][c];
      }
    }
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        copy.boxes[r][c] = boxes[r][c];
      }
    }
    copy.currentPlayer = currentPlayer;
    copy.player1Score = player1Score;
    copy.player2Score = player2Score;
    return copy;
  }
}
