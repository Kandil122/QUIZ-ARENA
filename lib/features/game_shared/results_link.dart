import '../../app/router/route_names.dart';

/// Query key that tells the Results screen which saved match to show.
const String resultsMatchIdKey = 'matchId';

/// The Results location for [matchId].
String resultsLocation(String matchId) => Uri(
  path: RouteNames.results,
  queryParameters: <String, String>{resultsMatchIdKey: matchId},
).toString();
