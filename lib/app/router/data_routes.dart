import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/fake_pack_repository.dart';
import '../../domain/models/game_mode.dart';
import '../../domain/models/question_pack.dart';
import '../../domain/repositories/pack_repository.dart';
import '../../features/question_packs/pack_actions.dart';
import '../../features/question_packs/pack_detail_screen.dart';
import '../../features/question_packs/packs_screen.dart';
import '../../features/question_packs/packs_view_model.dart';
import 'route_names.dart';

/// Owner: Member C. Question Packs routes.
List<GoRoute> dataRoutes({
  required ValueChanged<Brightness> onToggleTheme,
}) => <GoRoute>[
  GoRoute(
    path: RouteNames.packs,
    name: 'packs',
    builder: (context, state) => ChangeNotifierProvider<PacksViewModel>(
      create: (context) {
        final viewModel = PacksViewModel(repository: _packRepository(context));
        unawaited(viewModel.load());
        return viewModel;
      },
      child: Builder(
        builder: (context) => PacksScreen(
          onToggleTheme: onToggleTheme,
          navigation: _navigation(
            context,
            onOpenDetail: (pack) async {
              await context.push(RouteNames.packDetailPath(pack.id));
              // The pack may have been shared or deleted on its own screen.
              if (context.mounted) {
                unawaited(context.read<PacksViewModel>().load());
              }
            },
          ),
        ),
      ),
    ),
  ),
  GoRoute(
    path: RouteNames.packDetail,
    name: 'packDetail',
    builder: (context, state) {
      final packId = state.pathParameters[RouteParamKeys.packId] ?? '';
      return ChangeNotifierProvider<PacksViewModel>(
        create: (context) {
          final viewModel = PacksViewModel(
            repository: _packRepository(context),
          );
          unawaited(viewModel.load(selectId: packId));
          return viewModel;
        },
        child: Builder(
          builder: (context) => PackDetailScreen(
            packId: packId,
            navigation: _navigation(context, onOpenDetail: (_) {}),
            onDeleted: () =>
                context.canPop() ? context.pop() : context.go(RouteNames.packs),
          ),
        ),
      );
    },
  ),
];

/// The app always provides a [PackRepository] (data_providers.dart). The
/// fallback keeps router-only tests, which pump no providers, working.
PackRepository _packRepository(BuildContext context) =>
    context.read<PackRepository?>() ?? FakePackRepository();

PackNavigation _navigation(
  BuildContext context, {
  required ValueChanged<QuestionPack> onOpenDetail,
}) => PackNavigation(
  onPlay: (pack) => context.push(
    Uri(
      path: RouteNames.gameSetup,
      queryParameters: <String, String>{
        RouteParamKeys.mode: GameMode.pack.name,
        RouteParamKeys.packId: pack.id,
      },
    ).toString(),
  ),
  // The pack editor and import screens come with C-04 (#37).
  onEdit: (_) => _comingSoon(context, 'The pack editor'),
  onCreate: () => _comingSoon(context, 'Creating packs'),
  onOpenDetail: onOpenDetail,
);

void _comingSoon(BuildContext context, String feature) {
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(content: Text('$feature arrives in the next update.')),
  );
}
