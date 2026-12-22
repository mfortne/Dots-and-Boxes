import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/game_models.dart';

class ScoreboardService {
  static const String _storageKey = 'dots_and_boxes_match_history_v1';
  static const int maxHistoryEntries = 500;

  Future<List<MatchRecord>> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return [];

    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final list = decoded
          .whereType<Map<String, dynamic>>()
          .map(MatchRecord.fromJson)
          .toList();
      list.sort((a, b) => b.date.compareTo(a.date));
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveMatch(MatchRecord record) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await loadHistory();
    current.insert(0, record);
    final capped = current.length > maxHistoryEntries
        ? current.sublist(0, maxHistoryEntries)
        : current;
    final encoded = jsonEncode(capped.map((e) => e.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
  }

  Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}
