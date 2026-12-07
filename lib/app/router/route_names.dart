abstract final class RouteNames {
  static const splash = '/';
  static const auth = '/auth';
  static const home = '/home';
  static const gameSetup = '/game/setup';
  static const question = '/game/question';
  static const results = '/game/results';
  static const dailyChallenge = '/game/daily';
  static const challenge = '/game/challenge';
  static const packs = '/packs';
  static const packDetail = '/packs/:packId';
  static const leaderboard = '/leaderboard';
  static const profile = '/profile';
  static const settings = '/settings';

  static String packDetailPath(String packId) =>
      '/packs/${Uri.encodeComponent(packId)}';
}

abstract final class RouteParamKeys {
  static const packId = 'packId';
  static const challengeId = 'challengeId';
  static const uid = 'uid';
  static const category = 'category';
  static const difficulty = 'difficulty';
  static const mode = 'mode';
}
