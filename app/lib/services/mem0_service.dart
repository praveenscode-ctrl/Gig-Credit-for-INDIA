import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'gig_logger.dart';

/// Mem0 — Persistent Explainability Memory
/// ========================================
/// Retains a returning user's previous scores, prior "what-if"
/// simulation results, and whether they acted on earlier advice
/// (e.g., filed ITR, joined PM-SYM).  This turns the one-time
/// static score report into an ongoing personalized coaching
/// loop across sessions — no need to re-upload documents or
/// re-explain context each time.
///
/// Integration Points:
///   1. Post-score generation → store score + factors + advice
///   2. Pre-score generation  → retrieve prior context for comparison
///   3. Report screen          → "Since your last check..." section
///
/// API: Mem0 Platform (https://docs.mem0.ai/)
class Mem0Service {
  static const String _baseUrl = 'https://api.mem0.ai/v1';
  final String _apiKey;
  final String _userId;

  Mem0Service({required String apiKey, required String userId})
      : _apiKey = apiKey,
        _userId = userId;

  Map<String, String> get _headers => {
        'Authorization': 'Token $_apiKey',
        'Content-Type': 'application/json',
      };

  // ─── Store Score Memory ─────────────────────────────────────

  /// Store a new score event as a memory in Mem0.
  /// This creates a persistent record of the user's score, grade,
  /// top factors, and advice so the next session can reference it.
  Future<void> storeScoreMemory({
    required int score,
    required String grade,
    required String riskBand,
    required List<String> strengths,
    required List<String> concerns,
    required List<String> adviceGiven,
    required DateTime generatedAt,
  }) async {
    GigLogger.sectionHeader('MEM0 — STORING SCORE MEMORY');
    GigLogger.data('User', _userId);
    GigLogger.data('Score', '$score ($grade)');
    GigLogger.data('Strengths', '${strengths.length} items');
    GigLogger.data('Advice', '${adviceGiven.length} items');

    final memoryText = _buildMemoryText(
      score: score,
      grade: grade,
      riskBand: riskBand,
      strengths: strengths,
      concerns: concerns,
      adviceGiven: adviceGiven,
      generatedAt: generatedAt,
    );

    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/memories/'),
        headers: _headers,
        body: jsonEncode({
          'messages': [
            {
              'role': 'user',
              'content': memoryText,
            }
          ],
          'user_id': _userId,
          'metadata': {
            'type': 'score_event',
            'score': score,
            'grade': grade,
            'risk_band': riskBand,
            'generated_at': generatedAt.toIso8601String(),
            'app': 'gigcredit',
          },
        }),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200 || response.statusCode == 201) {
        GigLogger.ok('Mem0: Score memory stored successfully');
        // Also cache locally for offline access
        await _cacheLocally(score, grade, adviceGiven, generatedAt);
      } else {
        GigLogger.warn('Mem0 store failed: HTTP ${response.statusCode}');
        // Fallback: cache locally even if cloud fails
        await _cacheLocally(score, grade, adviceGiven, generatedAt);
      }
    } catch (e) {
      GigLogger.warn('Mem0 store error: $e (cached locally)');
      await _cacheLocally(score, grade, adviceGiven, generatedAt);
    }
  }

  // ─── Retrieve Previous Context ──────────────────────────────

  /// Retrieve the user's previous score memories from Mem0.
  /// Returns a list of past score events for comparison display.
  Future<List<Map<String, dynamic>>> getPreviousScores() async {
    GigLogger.sectionHeader('MEM0 — RETRIEVING SCORE HISTORY');
    GigLogger.data('User', _userId);
    GigLogger.processing('Fetching from Mem0...');

    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/memories/?user_id=$_userId'),
        headers: _headers,
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final memories = data['results'] as List? ?? [];

        // Filter only score_event memories
        final scoreMemories = memories
            .where((m) =>
                m['metadata']?['type'] == 'score_event' &&
                m['metadata']?['app'] == 'gigcredit')
            .map<Map<String, dynamic>>((m) => {
                  'score': m['metadata']?['score'] ?? 0,
                  'grade': m['metadata']?['grade'] ?? 'N/A',
                  'risk_band': m['metadata']?['risk_band'] ?? 'Unknown',
                  'generated_at': m['metadata']?['generated_at'] ?? '',
                  'memory': m['memory'] ?? '',
                })
            .toList();

        GigLogger.ok('Mem0: Found ${scoreMemories.length} previous score(s)');

        for (final mem in scoreMemories.take(3)) {
          GigLogger.data(
            '  ${mem['generated_at'].toString().substring(0, 10)}',
            'Score: ${mem['score']} (${mem['grade']})',
          );
        }

        return scoreMemories;
      } else {
        GigLogger.warn('Mem0 fetch failed: HTTP ${response.statusCode}');
        return await _getLocalCache();
      }
    } catch (e) {
      GigLogger.warn('Mem0 fetch error: $e (using local cache)');
      return await _getLocalCache();
    }
  }

  // ─── Search Specific Advice ─────────────────────────────────

  /// Search if user was previously advised to take a specific action.
  /// Used to check: "Did we tell them to file ITR last time?"
  Future<bool> wasAdvised(String adviceTopic) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/memories/search/'),
        headers: _headers,
        body: jsonEncode({
          'query': adviceTopic,
          'user_id': _userId,
          'limit': 5,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final results = data['results'] as List? ?? [];
        final found = results.isNotEmpty;
        GigLogger.data('Mem0 Search', '"$adviceTopic" → ${found ? "FOUND" : "not found"}');
        return found;
      }
    } catch (_) {}
    return false;
  }

  // ─── Score Delta Comparison ─────────────────────────────────

  /// Compare current score against the most recent stored score.
  /// Returns a human-readable delta string for the report.
  Future<Map<String, dynamic>?> getScoreDelta(int currentScore) async {
    final history = await getPreviousScores();
    if (history.isEmpty) return null;

    // Sort by date descending
    history.sort((a, b) =>
        (b['generated_at'] ?? '').compareTo(a['generated_at'] ?? ''));

    final previous = history.first;
    final previousScore = previous['score'] as int? ?? 0;
    final delta = currentScore - previousScore;

    GigLogger.sectionHeader('MEM0 — SCORE DELTA');
    GigLogger.data('Previous', '$previousScore (${previous['grade']})');
    GigLogger.data('Current', '$currentScore');
    GigLogger.data('Change', '${delta >= 0 ? "+$delta" : "$delta"} points');

    return {
      'previous_score': previousScore,
      'previous_grade': previous['grade'],
      'previous_date': previous['generated_at'],
      'delta': delta,
      'direction': delta > 0 ? 'improved' : (delta < 0 ? 'declined' : 'unchanged'),
      'message': delta > 0
          ? 'Your score improved by $delta points since your last check!'
          : delta < 0
              ? 'Your score dropped by ${delta.abs()} points. Check the advice below.'
              : 'Your score is the same as your last check.',
    };
  }

  // ─── Internal Helpers ───────────────────────────────────────

  String _buildMemoryText({
    required int score,
    required String grade,
    required String riskBand,
    required List<String> strengths,
    required List<String> concerns,
    required List<String> adviceGiven,
    required DateTime generatedAt,
  }) {
    final buf = StringBuffer();
    buf.writeln('GigCredit Score Report — ${generatedAt.toIso8601String()}');
    buf.writeln('Score: $score | Grade: $grade | Risk: $riskBand');
    if (strengths.isNotEmpty) {
      buf.writeln('Strengths: ${strengths.join(", ")}');
    }
    if (concerns.isNotEmpty) {
      buf.writeln('Concerns: ${concerns.join(", ")}');
    }
    if (adviceGiven.isNotEmpty) {
      buf.writeln('Advice given: ${adviceGiven.join("; ")}');
    }
    return buf.toString();
  }

  Future<void> _cacheLocally(
      int score, String grade, List<String> advice, DateTime generatedAt) async {
    final prefs = await SharedPreferences.getInstance();
    final history = prefs.getStringList('mem0_score_history') ?? [];
    history.add(jsonEncode({
      'score': score,
      'grade': grade,
      'advice': advice,
      'generated_at': generatedAt.toIso8601String(),
    }));
    // Keep only last 10 entries
    if (history.length > 10) {
      history.removeRange(0, history.length - 10);
    }
    await prefs.setStringList('mem0_score_history', history);
  }

  Future<List<Map<String, dynamic>>> _getLocalCache() async {
    final prefs = await SharedPreferences.getInstance();
    final history = prefs.getStringList('mem0_score_history') ?? [];
    return history
        .map((s) => jsonDecode(s) as Map<String, dynamic>)
        .toList()
        .reversed
        .toList();
  }
}
