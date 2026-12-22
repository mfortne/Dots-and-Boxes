import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/game_models.dart';
import '../services/scoreboard_service.dart';

class ScoreboardScreen extends StatefulWidget {
  const ScoreboardScreen({super.key});

  @override
  State<ScoreboardScreen> createState() => _ScoreboardScreenState();
}

class _ScoreboardScreenState extends State<ScoreboardScreen> {
  final ScoreboardService _service = ScoreboardService();
  List<MatchRecord> _history = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await _service.loadHistory();
    if (!mounted) return;
    setState(() {
      _history = data;
      _loading = false;
    });
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Scoreboard?'),
        content: const Text(
          'This will permanently remove all saved match history on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _service.clearHistory();
      await _load();
    }
  }

  Future<void> _exportCsv() async {
    final buf = StringBuffer('Date,Player 1,Score 1,Player 2,Score 2,Winner,Board,Mode,Difficulty\n');
    for (final m in _history) {
      buf.writeln(
        '"${m.date.toIso8601String()}","${m.player1Name}",${m.player1Score},'
        '"${m.player2Name}",${m.player2Score},"${m.winnerName}",'
        '"${m.boardLabel}","${m.mode.name}","${m.difficulty?.name ?? ''}"',
      );
    }
    await Clipboard.setData(ClipboardData(text: buf.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Scoreboard copied as CSV')),
    );
  }

  Map<String, _PlayerStats> _computeLeaderboard() {
    final stats = <String, _PlayerStats>{};
    for (final m in _history) {
      final p1Display = m.player1Name.trim();
      final p2Display = m.player2Name.trim();
      final p1Key = p1Display.toLowerCase();
      final p2Key = p2Display.toLowerCase();
      final winnerKey = m.winnerName.trim().toLowerCase();

      stats.putIfAbsent(
        p1Key,
        () => _PlayerStats(name: p1Display, color: Color(m.player1ColorValue)),
      );
      stats.putIfAbsent(
        p2Key,
        () => _PlayerStats(name: p2Display, color: Color(m.player2ColorValue)),
      );

      final s1 = stats[p1Key]!;
      s1.games++;
      s1.totalBoxes += m.player1Score;
      if (winnerKey == p1Key) s1.wins++;

      final s2 = stats[p2Key]!;
      s2.games++;
      s2.totalBoxes += m.player2Score;
      if (winnerKey == p2Key) s2.wins++;
    }
    return stats;
  }

  String _formatDate(DateTime dt) {
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year} • $h:$m $ampm';
  }

  @override
  Widget build(BuildContext context) {
    final leaderboard = _computeLeaderboard().values.toList()
      ..sort((a, b) {
        final cmp = b.wins.compareTo(a.wins);
        if (cmp != 0) return cmp;
        return b.totalBoxes.compareTo(a.totalBoxes);
      });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scoreboard & History'),
        actions: [
          if (_history.isNotEmpty) ...[
            IconButton(
              icon: const Icon(Icons.copy_outlined),
              tooltip: 'Copy CSV',
              onPressed: _exportCsv,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Clear history',
              onPressed: _confirmClear,
            ),
          ],
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _history.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.emoji_events_outlined,
                          size: 64,
                          color: Theme.of(context).colorScheme.outline,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No matches recorded yet',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Finish a game to start tracking winners, scores, and dates.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'All-Time Leaders',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: Column(
                        children: leaderboard.asMap().entries.map((entry) {
                          final rank = entry.key + 1;
                          final s = entry.value;
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: s.color.withValues(alpha: 0.18),
                              child: Text(
                                '#$rank',
                                style: TextStyle(
                                  color: s.color,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            title: Text(
                              s.name,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text('${s.games} games • ${s.totalBoxes} boxes'),
                            trailing: Chip(
                              label: Text('${s.wins} ${s.wins == 1 ? 'win' : 'wins'}'),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Match History (${_history.length})',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 8),
                    ..._history.map((m) {
                      final isDraw = m.winnerName == 'Draw';
                      final p1Win = m.winnerName == m.player1Name;
                      final winColor = isDraw
                          ? Colors.grey
                          : Color(p1Win ? m.player1ColorValue : m.player2ColorValue);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: winColor.withValues(alpha: 0.18),
                            child: Icon(
                              isDraw ? Icons.handshake_outlined : Icons.emoji_events,
                              color: winColor,
                            ),
                          ),
                          title: Text(
                            isDraw ? 'Draw' : 'Winner: ${m.winnerName}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 2),
                              Text(
                                '${m.player1Name} ${m.player1Score} – ${m.player2Score} ${m.player2Name}',
                              ),
                              Text(
                                '${m.boardLabel}'
                                '${m.mode == GameMode.vsComputer && m.difficulty != null ? ' • AI (${m.difficulty!.label})' : ' • 2P'}'
                                ' • ${_formatDate(m.date)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                          isThreeLine: true,
                        ),
                      );
                    }),
                  ],
                ),
    );
  }
}

class _PlayerStats {
  final String name;
  final Color color;
  int games = 0;
  int wins = 0;
  int totalBoxes = 0;

  _PlayerStats({required this.name, required this.color});
}
