import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

class ChessVoiceService {
  static final FlutterTts _flutterTts = FlutterTts();
  static const gomokuWinAnnouncement = "五子连心天下无双";
  static bool _isInitialized = false;
  static bool _isEnabled = true; // User can toggle voice in UI if desired

  // Initialize TTS configuration
  static Future<void> init() async {
    if (_isInitialized) return;
    try {
      // Set language to Chinese
      await _flutterTts.setLanguage("zh-CN");

      // Set default parameters
      await _flutterTts.setSpeechRate(0.55);
      await _flutterTts.setVolume(1.0);
      await _flutterTts.setPitch(1.0);

      _isInitialized = true;
      if (kDebugMode) {
        print("ChessVoiceService initialized successfully.");
      }
    } catch (e) {
      if (kDebugMode) {
        print("Failed to initialize ChessVoiceService: $e");
      }
    }
  }

  // Toggle voice announcements
  static void setEnabled(bool enabled) {
    _isEnabled = enabled;
  }

  static bool get isEnabled => _isEnabled;

  // Speak a text string safely
  static Future<void> speak(String text) async {
    if (!_isEnabled) return;

    // Lazy initialization
    if (!_isInitialized) {
      await init();
    }

    try {
      await _flutterTts.stop(); // Stop any current speech
      await _flutterTts.speak(text);
    } catch (e) {
      if (kDebugMode) {
        print("TTS speak error: $e");
      }
    }
  }

  // Quick helper methods
  static void announceCheck() {
    speak("将军");
  }

  static void announceCheckmate(String style) {
    if (style == '绝杀无解') {
      speak("绝杀无解");
    } else {
      speak("绝杀无解，$style");
    }
  }

  static void announceStalemate() {
    speak("无步可走，困毙");
  }

  static void announceForfeit(String reason) {
    speak("违规判负");
  }

  static void announceDraw() {
    speak("双方和棋");
  }

  static void announceWinner(String winnerName) {
    speak("$winnerName胜利");
  }

  static void announceGomokuWin() {
    speak(gomokuWinAnnouncement);
  }
}
