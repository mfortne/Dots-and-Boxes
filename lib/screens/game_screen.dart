import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../logic/ai_player.dart';
import '../logic/game_engine.dart';
import '../models/game_models.dart';
import '../services/preferences_service.dart';
import '../services/scoreboard_service.dart';
import '../widgets/board_widget.dart';
import 'scoreboard_screen.dart';

class GameScreen extends StatefulWidget {
  final GameMode mode;
  final AiDifficulty difficulty;
  final StartingPlayer startingPlayer;
  final BoardPreset preset;
  final PlayerConfig player1;
  final PlayerConfig player2;
  final GameEngine? resumedEngine;

  const GameScreen({
    super.key,
    required this.mode,
    required this.difficulty,
    this.startingPlayer = StartingPlayer.player1,
    required this.preset,
    required this.player1,
    required this.player2,
    this.resumedEngine,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late GameEngine _engine;
  final AiPlayer _ai = AiPlayer();
  final ScoreboardService _scoreboard = ScoreboardService();
  final PreferencesService _prefs = PreferencesService();
  final TransformationController _transformController = TransformationController();
  final Random _random = Random();

  Timer? _aiTimer;
  int _aiGeneration = 0;
  int _lastStarter = 1;
  bool _aiThinking = false;
  bool _savedMatch = false;
  Edge? _hintEdge;

  @override
  void initState() {
    super.initState();
    if (widget.resumedEngine != null) {
      _engine = widget.resumedEngine!;
      _lastStarter = _engine.currentPlayer;
    } else {
      final starter = _resolveStartingPlayer(isRematch: false);
      _lastStarter = starter;
      _engine = GameEngine(
        rows: widget.preset.rows,
        cols: widget.preset.cols,
        startingPlayer: starter,
      );
      _persistInProgress();
    }

    if (!_engine.isGameOver &&
        widget.mode == GameMode.vsComputer &&
        _engine.currentPlayer == 2) {
      _scheduleAiMove();
    }
  }

  @override
  void dispose() {
    _cancelAi();
    _transformController.dispose();
    super.dispose();
  }

  int _resolveStartingPlayer({required bool isRematch}) {
    switch (widget.startingPlayer) {
      case StartingPlayer.player1:
        return 1;
      case StartingPlayer.player2:
        return 2;
      case StartingPlayer.random:
        return _random.nextBool() ? 1 : 2;
      case StartingPlayer.alternate:
        if (!isRematch) return 1;
        return _lastStarter == 1 ? 2 : 1;
    }
  }

  void _cancelAi() {
    _aiGeneration++;
    _aiTimer?.cancel();
    _aiTimer = null;
    _aiThinking = false;
  }

  bool get _isHumanTurn {
    if (_engine.isGameOver || _aiThinking) return false;
    if (widget.mode == GameMode.vsComputer && _engine.currentPlayer == 2) {
      return false;
    }
    return true;
  }

  void _persistInProgress() {
    if (_engine.isGameOver) {
      _prefs.clearSavedGame();
      return;
    }
    _prefs.saveGame(SavedGame(
      mode: widget.mode,
      difficulty: widget.difficulty,
      startingPlayer: widget.startingPlayer,
      preset: widget.preset,
      player1: widget.player1,
      player2: widget.player2,
      engine: _engine,
    ));
  }

  void _handleEdgeTap(Edge edge) {
    if (!_isHumanTurn) return;
    _applyMove(edge);
  }

  void _applyMove(Edge edge) {
    final gained = _engine.claimEdge(edge);
    if (gained < 0) return;

    HapticFeedback.selectionClick();
    if (gained > 0) {
      HapticFeedback.lightImpact();
    }

    setState(() {
      _hintEdge = null;
    });

    if (_engine.isGameOver) {
      _prefs.clearSavedGame();
      _onGameOver();
      return;
    }

    _persistInProgress();

    if (widget.mode == GameMode.vsComputer && _engine.currentPlayer == 2) {
      _scheduleAiMove();
    }
  }

  void _scheduleAiMove() {
    _cancelAi();
    final gen = _aiGeneration;
    setState(() => _aiThinking = true);

    _aiTimer = Timer(const Duration(milliseconds: 350), () {
      if (!mounted ||
          gen != _aiGeneration ||
          _engine.isGameOver ||
          _engine.currentPlayer != 2) {
        if (mounted && gen == _aiGeneration) {
          setState(() => _aiThinking = false);
        }
        return;
      }

      final move = _ai.chooseMove(_engine, widget.difficulty);
      setState(() => _aiThinking = false);
      _applyMove(move);
    });
  }

  void _undo() {
    if (!_engine.canUndo || _aiThinking) return;
    _cancelAi();
    setState(() {
      _hintEdge = null;
      _engine.undo();
      if (widget.mode == GameMode.vsComputer) {
        while (_engine.canUndo && _engine.currentPlayer == 2) {
          _engine.undo();
        }
      }
      _savedMatch = false;
    });
    _persistInProgress();
  }

  void _showHint() {
    if (!_isHumanTurn || _engine.isGameOver) return;
    final suggestion = _ai.chooseMove(_engine, AiDifficulty.hard);
    setState(() => _hintEdge = suggestion);
  }

  void _restart() {
    _cancelAi();
    final starter = _resolveStartingPlayer(isRematch: true);
    _lastStarter = starter;
    setState(() {
      _engine.reset(startingPlayer: starter);
      _savedMatch = false;
      _hintEdge = null;
      _transformController.value = Matrix4.identity();
    });
    _persistInProgress();

    if (widget.mode == GameMode.vsComputer && _engine.currentPlayer == 2) {
      _scheduleAiMove();
    }
  }

  Future<void> _onGameOver() async {
    if (!_savedMatch) {
      _savedMatch = true;
      final winner = _engine.winner;
      final winnerName = winner == 1
          ? widget.player1.displayName
          : winner == 2
              ? widget.player2.displayName
              : 'Draw';

      final record = MatchRecord(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        date: DateTime.now(),
        player1Name: widget.player1.displayName,
        player1Score: _engine.player1Score,
        player1ColorValue: widget.player1.color.toARGB32(),
        player2Name: widget.player2.displayName,
        player2Score: _engine.player2Score,
        player2ColorValue: widget.player2.color.toARGB32(),
        winnerName: winnerName,
        boardLabel: widget.preset.label,
        mode: widget.mode,
        difficulty: widget.mode == GameMode.vsComputer ? widget.difficulty : null,
      );
      await _scoreboard.saveMatch(record);
    }

    if (!mounted) return;
    final winner = _engine.winner;
    final title = winner == 0
        ? "It's a Draw!"
        : '${winner == 1 ? widget.player1.displayName : widget.player2.displayName} Wins!';
    final color = winner == 1
        ? widget.player1.color
        : winner == 2
            ? widget.player2.color
            : Theme.of(context).colorScheme.primary;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          winner == 0 ? Icons.handshake_outlined : Icons.emoji_events,
          size: 48,
          color: color,
        ),
        title: Text(title),
        content: Text(
          '${widget.player1.displayName}: ${_engine.player1Score}\n'
          '${widget.player2.displayName}: ${_engine.player2Score}\n\n'
          'Result saved to your scoreboard.',
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ScoreboardScreen()),
              );
            },
            child: const Text('Scoreboard'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              _restart();
            },
            child: const Text('Play Again'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLargeBoard = widget.preset.rows >= 10 || widget.preset.cols >= 10;

    return Scaffold(
      appBar: AppBar(
        title: Text('Dots & Boxes • ${widget.preset.label}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.emoji_events_outlined),
            tooltip: 'Scoreboard',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ScoreboardScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Score header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: _ScoreCard(
                      player: widget.player1,
                      score: _engine.player1Score,
                      isActive: !_engine.isGameOver && _engine.currentPlayer == 1,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ScoreCard(
                      player: widget.player2,
                      score: _engine.player2Score,
                      isActive: !_engine.isGameOver && _engine.currentPlayer == 2,
                      subtitle: _aiThinking ? 'Thinking...' : null,
                    ),
                  ),
                ],
              ),
            ),

            // Progress bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: LinearProgressIndicator(
                value: _engine.totalBoxes == 0
                    ? 0
                    : _engine.claimedBoxes / _engine.totalBoxes,
                borderRadius: BorderRadius.circular(4),
                minHeight: 5,
              ),
            ),

            // Interactive board
            Expanded(
              child: isLargeBoard
                  ? InteractiveViewer(
                      transformationController: _transformController,
                      minScale: 0.8,
                      maxScale: 4.0,
                      boundaryMargin: const EdgeInsets.all(80),
                      child: Center(
                        child: BoardWidget(
                          engine: _engine,
                          player1: widget.player1,
                          player2: widget.player2,
                          enabled: _isHumanTurn,
                          hintEdge: _hintEdge,
                          onEdgeTap: _handleEdgeTap,
                        ),
                      ),
                    )
                  : BoardWidget(
                      engine: _engine,
                      player1: widget.player1,
                      player2: widget.player2,
                      enabled: _isHumanTurn,
                      hintEdge: _hintEdge,
                      onEdgeTap: _handleEdgeTap,
                    ),
            ),

            if (isLargeBoard)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'Pinch or scroll to zoom • Drag to pan',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),

            // Bottom action bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  TextButton.icon(
                    onPressed: _engine.canUndo && !_aiThinking ? _undo : null,
                    icon: const Icon(Icons.undo),
                    label: const Text('Undo'),
                  ),
                  TextButton.icon(
                    onPressed: _isHumanTurn ? _showHint : null,
                    icon: const Icon(Icons.lightbulb_outline),
                    label: const Text('Hint'),
                  ),
                  TextButton.icon(
                    onPressed: _restart,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Restart'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  final PlayerConfig player;
  final int score;
  final bool isActive;
  final String? subtitle;

  const _ScoreCard({
    required this.player,
    required this.score,
    required this.isActive,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final color = player.color;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isActive
            ? color.withValues(alpha: 0.14)
            : Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive ? color : Colors.transparent,
          width: 2,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: color,
            child: Text(
              player.initials,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  subtitle ?? (isActive ? 'Your turn' : 'Waiting'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Text(
            '$score',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
          ),
        ],
      ),
    );
  }
}
