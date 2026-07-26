import 'dart:convert';
import 'package:http/http.dart' as http;
import 'gig_logger.dart';

/// Gnani AI — Voice-Based Multilingual Explainability
/// Converts GigCredit score reports into spoken audio output
/// so low-literacy gig workers can hear their score breakdown
/// in Tamil, Hindi, Telugu, Kannada, or English.
///
/// Integration Points:
///   1. Report screen → "Listen to your score" button
///   2. Post-score generation → auto-play summary in user's language
///
/// API: Gnani AI Aura TTS (Text-to-Speech)
/// Docs: https://docs.gnani.ai/
class GnaniVoiceService {
  // Gnani AI Aura TTS endpoint
  static const String _baseUrl = 'https://asr.gnani.ai/tts/v1/synthesize';
  final String _apiKey;

  GnaniVoiceService({required String apiKey}) : _apiKey = apiKey;

  /// Supported Indian languages for score explanation
  static const Map<String, String> supportedLanguages = {
    'en': 'English',
    'ta': 'Tamil',
    'hi': 'Hindi',
    'te': 'Telugu',
    'kn': 'Kannada',
  };

  /// Gnani AI voice model IDs per language
  static const Map<String, String> _voiceModels = {
    'en': 'en-IN-female-1',
    'ta': 'ta-IN-female-1',
    'hi': 'hi-IN-female-1',
    'te': 'te-IN-female-1',
    'kn': 'kn-IN-female-1',
  };

  /// Synthesize speech from the score explanation text.
  /// Returns raw audio bytes (WAV format) that can be played via audioplayers.
  ///
  /// [text] — The score explanation text (already translated by Groq LLaMA)
  /// [languageCode] — ISO 639-1 code ('ta', 'hi', 'te', 'kn', 'en')
  Future<List<int>?> synthesizeSpeech(String text, String languageCode) async {
    final voiceModel = _voiceModels[languageCode] ?? _voiceModels['en']!;
    final langName = supportedLanguages[languageCode] ?? 'English';

    GigLogger.sectionHeader('GNANI AI — VOICE SYNTHESIS');
    GigLogger.data('Language', langName);
    GigLogger.data('Voice Model', voiceModel);
    GigLogger.data('Text Length', '${text.length} chars');
    GigLogger.processing('Sending to Gnani AI Aura TTS...');

    try {
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {
          'Authorization': 'Bearer $_apiKey',
          'Content-Type': 'application/json',
          'Accept': 'audio/wav',
        },
        body: jsonEncode({
          'text': text,
          'lang': languageCode,
          'voice': voiceModel,
          'speed': 0.95,        // slightly slower for clarity
          'pitch': 1.0,
          'format': 'wav',
          'sample_rate': 22050,
        }),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        GigLogger.ok('Gnani AI TTS: ${response.bodyBytes.length} bytes audio received');
        GigLogger.data('Audio Format', 'WAV 22050Hz');
        return response.bodyBytes;
      } else {
        GigLogger.warn('Gnani AI TTS failed: HTTP ${response.statusCode}');
        GigLogger.info('Falling back to text-only display');
        return null;
      }
    } catch (e) {
      GigLogger.warn('Gnani AI TTS error: $e');
      GigLogger.info('Voice output unavailable — text-only mode');
      return null;
    }
  }

  /// Build a concise spoken summary from the score report data.
  /// This is the text that gets sent to Gnani AI for voice synthesis.
  static String buildSpokenSummary({
    required int score,
    required String grade,
    required String userName,
    required List<String> strengths,
    required List<String> concerns,
    required List<String> suggestions,
  }) {
    final buffer = StringBuffer();

    buffer.writeln('Namaste $userName.');
    buffer.writeln('Your GigCredit score is $score out of 900.');
    buffer.writeln('Your grade is $grade.');

    if (strengths.isNotEmpty) {
      buffer.writeln('Your strengths are: ${strengths.take(3).join(", ")}.');
    }

    if (concerns.isNotEmpty) {
      buffer.writeln('Areas to improve: ${concerns.take(3).join(", ")}.');
    }

    if (suggestions.isNotEmpty) {
      buffer.writeln('Our suggestion: ${suggestions.first}.');
    }

    return buffer.toString();
  }
}
