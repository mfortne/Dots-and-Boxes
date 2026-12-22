import 'dart:math';

import '../models/game_models.dart';
import 'game_engine.dart';

class AiPlayer {
  final Random _random = Random();

  Edge chooseMove(GameEngine engine, AiDifficulty difficulty) {
    final available = engine.availableEdges();
    if (available.isEmpty) {
      throw StateError('No available edges to play.');
    }

    switch (difficulty) {
      case AiDifficulty.easy:
        return _easyMove(engine, available);
      case AiDifficulty.medium:
        return _mediumMove(engine, available);
      case AiDifficulty.hard:
        return _hardMove(engine, available);
    }
  }

  Edge _easyMove(GameEngine engine, List<Edge> available) {
    // 50% chance to take a scoring move, otherwise play randomly
    final scoring = _scoringMoves(engine, available);
    if (scoring.isNotEmpty && _random.nextBool()) {
      return scoring[_random.nextInt(scoring.length)];
    }
    return available[_random.nextInt(available.length)];
  }

  Edge _mediumMove(GameEngine engine, List<Edge> available) {
    // Always complete a box if available
    final scoring = _scoringMoves(engine, available);
    if (scoring.isNotEmpty) {
      return scoring[_random.nextInt(scoring.length)];
    }

    // Prefer safe moves that don't give the opponent a 3-sided box
    final safe = _safeMoves(engine, available);
    if (safe.isNotEmpty) {
      return safe[_random.nextInt(safe.length)];
    }

    // Otherwise pick randomly
    return available[_random.nextInt(available.length)];
  }

  Edge _hardMove(GameEngine engine, List<Edge> available) {
    // Always take a box that completes immediately (preferring double-box moves)
    final scoring = _scoringMoves(engine, available);
    if (scoring.isNotEmpty) {
      scoring.sort((a, b) {
        final aGain = _boxesCompletedBy(engine, a);
        final bGain = _boxesCompletedBy(engine, b);
        return bGain.compareTo(aGain);
      });
      return scoring.first;
    }

    // Prefer safe moves (no adjacent box becomes 3-sided)
    final safe = _safeMoves(engine, available);
    if (safe.isNotEmpty) {
      return safe[_random.nextInt(safe.length)];
    }

    // Forced sacrifice: simulate each move and pick the one giving the smallest chain
    Edge bestEdge = available.first;
    int smallestChain = 1 << 30;

    // Limit simulation samples on huge boards (e.g. 20x20) to stay instant
    final candidates = available.length > 80
        ? (List<Edge>.from(available)..shuffle(_random)).take(80).toList()
        : available;

    for (final edge in candidates) {
      final chainLen = _estimateOpponentChain(engine, edge);
      if (chainLen < smallestChain) {
        smallestChain = chainLen;
        bestEdge = edge;
        if (smallestChain <= 1) break;
      }
    }

    return bestEdge;
  }

  List<Edge> _scoringMoves(GameEngine engine, List<Edge> available) {
    return available.where((e) => _boxesCompletedBy(engine, e) > 0).toList();
  }

  int _boxesCompletedBy(GameEngine engine, Edge edge) {
    int count = 0;
    for (final (br, bc) in engine.adjacentBoxes(edge)) {
      if (engine.countBoxSides(br, bc) == 3) count++;
    }
    return count;
  }

  List<Edge> _safeMoves(GameEngine engine, List<Edge> available) {
    return available.where((e) {
      for (final (br, bc) in engine.adjacentBoxes(e)) {
        if (engine.countBoxSides(br, bc) == 2) return false;
      }
      return true;
    }).toList();
  }

  /// Counts how many boxes the opponent could immediately chain after [edge].
  int _estimateOpponentChain(GameEngine engine, Edge edge) {
    final sim = engine.clone();
    sim.claimEdge(edge);

    int captured = 0;
    while (!sim.isGameOver) {
      final moves = sim.availableEdges();
      Edge? take;
      for (final m in moves) {
        if (_boxesCompletedBy(sim, m) > 0) {
          take = m;
          break;
        }
      }
      if (take == null) break;
      final gain = sim.claimEdge(take);
      if (gain <= 0) break;
      captured += gain;
    }
    return captured;
  }
}
