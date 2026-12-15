abstract final class RouteNames {
  static const root = '/';
  static const auth = '/auth';
  static const home = '/home';
  static const gameSetup = '/game/setup';
  static const question = '/game/question';
  static const results = '/game/results';
  static const dailyChallenge = '/game/daily';
  static const challenge = '/game/challenge/:challengeId';
  static const challengeDetail = '/challenges/:challengeId';
  static const packs = '/packs';
  static const packNew = '/packs/new';
  static const packImport = '/packs/import';
  static const packDetail = '/packs/:packId';
  static const packEdit = '/packs/:packId/edit';
  static const leaderboard = '/leaderboard';
  static const profile = '/profile';
  static const settings = '/settings';

  static String packDetailPath(String packId) =>
      '/packs/${Uri.encodeComponent(packId)}';

  static String packEditPath(String packId) =>
      '/packs/${Uri.encodeComponent(packId)}/edit';

  static String challengePath(String challengeId) =>
      '/game/challenge/${Uri.encodeComponent(challengeId)}';

  static String challengeDetailPath(String challengeId) =>
      '/challenges/${Uri.encodeComponent(challengeId)}';

  static String gameSetupPath({
    String? category,
    String? difficulty,
    String? mode,
  }) {
    final queryParameters = <String, String>{};
    if (category != null) {
      queryParameters[RouteParamKeys.category] = category;
    }
    if (difficulty != null) {
      queryParameters[RouteParamKeys.difficulty] = difficulty;
    }
    if (mode != null) {
      queryParameters[RouteParamKeys.mode] = mode;
    }
    return Uri(
      path: gameSetup,
      queryParameters: queryParameters.isEmpty ? null : queryParameters,
    ).toString();
  }

  static String profilePath({String? uid, String? tab}) {
    final queryParameters = <String, String>{};
    if (uid != null) queryParameters[RouteParamKeys.uid] = uid;
    if (tab != null) queryParameters[RouteParamKeys.tab] = tab;
    return Uri(
      path: profile,
      queryParameters: queryParameters.isEmpty ? null : queryParameters,
    ).toString();
  }
}

abstract final class RouteParamKeys {
  static const packId = 'packId';
  static const challengeId = 'challengeId';
  static const uid = 'uid';
  static const category = 'category';
  static const difficulty = 'difficulty';
  static const mode = 'mode';
  static const tab = 'tab';
}
