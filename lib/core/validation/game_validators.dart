/// Input rules for the Game Setup screen.
///
/// Every method returns an error message for the user, or null when the
/// value is fine. Owner: Member B.
class GameValidators {
  static const int minQuestions = 5;
  static const int maxQuestions = 50;
  static const int minPlayers = 2;
  static const int maxPlayers = 4;

  /// Number of questions: a whole number from 5 to 50.
  static String? amount(int? value) {
    if (value == null) return 'Enter the number of questions';
    if (value < minQuestions) {
      return 'Choose at least $minQuestions questions';
    }
    if (value > maxQuestions) {
      return 'Choose at most $maxQuestions questions';
    }
    return null;
  }

  /// Same rule, for a text field. The text must be a whole number.
  static String? amountText(String? text) {
    final value = int.tryParse((text ?? '').trim());
    if (value == null) return 'Enter a whole number';
    return amount(value);
  }

  /// Pass-and-play needs 2 to 4 players.
  static String? playerCount(int count) {
    if (count < minPlayers) {
      return 'Pass-and-play needs at least $minPlayers players';
    }
    if (count > maxPlayers) {
      return 'Pass-and-play allows at most $maxPlayers players';
    }
    return null;
  }

  /// One error (or null) for each name field, in the same order as [names].
  ///
  /// A name is wrong when it is empty, or when the same name (ignoring
  /// capital letters and spaces around it) already appeared above it.
  static List<String?> playerNameErrors(List<String> names) {
    final seen = <String>{};
    final errors = <String?>[];
    for (final name in names) {
      final key = name.trim().toLowerCase();
      if (key.isEmpty) {
        errors.add('Enter a name');
      } else if (seen.contains(key)) {
        errors.add('This name is already used');
      } else {
        seen.add(key);
        errors.add(null);
      }
    }
    return errors;
  }

  /// The first problem with the whole list of players, or null when the
  /// list is fine. Checks the number of players first, then each name.
  static String? playerNames(List<String> names) {
    final countError = playerCount(names.length);
    if (countError != null) return countError;

    for (final error in playerNameErrors(names)) {
      if (error != null) return error;
    }
    return null;
  }
}
