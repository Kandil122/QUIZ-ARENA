import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/responsive/breakpoints.dart';
import '../../data/repositories/fake_local_data.dart';
import '../../data/repositories/fake_pack_repository.dart';
import '../../domain/models/game_mode.dart';
import '../../domain/models/question_pack.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/pack_repository.dart';
import '../../features/question_packs/import_pack_screen.dart';
import '../../features/question_packs/import_pack_view_model.dart';
import '../../features/question_packs/pack_actions.dart';
import '../../features/question_packs/pack_detail_screen.dart';
import '../../features/question_packs/pack_editor_screen.dart';
import '../../features/question_packs/pack_editor_view_model.dart';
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
              // The pack may have been changed or deleted on its own screen.
              if (context.mounted) {
                unawaited(context.read<PacksViewModel>().load());
              }
            },
            onImport: () async {
              final packId = await context.push<String>(RouteNames.packImport);
              if (!context.mounted) return;
              await context.read<PacksViewModel>().load(selectId: packId);
              // "View pack" on the import screen: open it on phones; the
              // wide layout already shows the selected pack.
              if (packId != null && context.mounted && !isWideLayout(context)) {
                unawaited(context.push(RouteNames.packDetailPath(packId)));
              }
            },
          ),
        ),
      ),
    ),
  ),
  // Before packDetail, so "new" and "import" are not read as pack ids.
  GoRoute(
    path: RouteNames.packNew,
    name: 'packNew',
    builder: (context, state) => _editorRoute(context, packId: null),
  ),
  GoRoute(
    path: RouteNames.packImport,
    name: 'packImport',
    builder: (context, state) => ChangeNotifierProvider<ImportPackViewModel>(
      create: (context) =>
          ImportPackViewModel(repository: _packRepository(context)),
      child: Builder(
        builder: (context) => ImportPackScreen(
          onOpenPack: (pack) => context.canPop()
              ? context.pop(pack.id)
              : context.go(RouteNames.packDetailPath(pack.id)),
          onPlayPack: (pack) => _playPack(context, pack),
        ),
      ),
    ),
  ),
  GoRoute(
    path: RouteNames.packEdit,
    name: 'packEdit',
    builder: (context, state) => _editorRoute(
      context,
      packId: state.pathParameters[RouteParamKeys.packId] ?? '',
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

/// The pack editor for [packId], or for a new pack when it is null.
/// Saving goes back with the saved pack's id.
Widget _editorRoute(BuildContext context, {required String? packId}) =>
    ChangeNotifierProvider<PackEditorViewModel>(
      create: (context) {
        final viewModel = PackEditorViewModel(
          repository: _packRepository(context),
          authorUid: _ownerUid(context),
          packId: packId,
        );
        unawaited(viewModel.load());
        return viewModel;
      },
      child: Builder(
        builder: (context) => PackEditorScreen(
          onSaved: (pack) => context.canPop()
              ? context.pop(pack.id)
              : context.go(RouteNames.packDetailPath(pack.id)),
        ),
      ),
    );

/// The signed-in player writes the pack. Router-only tests have no auth.
String _ownerUid(BuildContext context) =>
    context.read<AuthRepository?>()?.currentUser?.uid ?? fakeLocalPlayerId;

PackNavigation _navigation(
  BuildContext context, {
  required ValueChanged<QuestionPack> onOpenDetail,
  VoidCallback? onImport,
}) => PackNavigation(
  onPlay: (pack) => _playPack(context, pack),
  onEdit: (pack) async {
    final packId = await context.push<String>(RouteNames.packEditPath(pack.id));
    if (packId != null && context.mounted) {
      unawaited(context.read<PacksViewModel>().load(selectId: packId));
    }
  },
  onCreate: () async {
    final packId = await context.push<String>(RouteNames.packNew);
    if (packId != null && context.mounted) {
      final viewModel = context.read<PacksViewModel>()
        ..setFilter(PacksFilter.all);
      unawaited(viewModel.load(selectId: packId));
    }
  },
  onOpenDetail: onOpenDetail,
  onImport: onImport,
);

void _playPack(BuildContext context, QuestionPack pack) {
  unawaited(
    context.push(
      Uri(
        path: RouteNames.gameSetup,
        queryParameters: <String, String>{
          RouteParamKeys.mode: GameMode.pack.name,
          RouteParamKeys.packId: pack.id,
        },
      ).toString(),
    ),
  );
}
