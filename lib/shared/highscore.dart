import 'package:shared_preferences/shared_preferences.dart';

/// Persists the player's best streak from [RandomGame] using [SharedPreferences].
class StreakHighScore {
  /// The [SharedPreferences] key under which the high score is stored.
  static const _highScoreKey = 'high_score';

  /// Saves [newScore] as the high score if it is greater than the stored one.
  static Future<void> saveHighScore(int newScore) async {
    final prefs = await SharedPreferences.getInstance();
    final currentHigh = prefs.getInt(_highScoreKey) ?? 0;

    if(newScore > currentHigh){
      await prefs.setInt(_highScoreKey, newScore);
    }
  }

  /// Returns the stored high score, or `0` if none has been saved yet.
  static Future<int> getHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_highScoreKey) ?? 0;
  }

  /// Resets the stored high score to `0`.
  ///
  /// Does nothing if no score has been saved yet.
  static Future<void> resetHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    final score = prefs.getInt(_highScoreKey);
    
    if(score != null && score >= 0){
      prefs.setInt(_highScoreKey, 0);
    }
  }
}