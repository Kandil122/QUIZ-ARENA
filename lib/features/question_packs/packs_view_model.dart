import 'package:flutter/foundation.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/question_pack.dart';
import '../../domain/repositories/pack_repository.dart';

/// Which packs the list shows.
enum PacksFilter { all, mine, imported }

enum PacksStatus { loading, ready, error }

/// State of the Packs list and the pack detail. Owner: Member C.
///
/// Provided above the screen by the route, so rotation and the phone/wide
/// switch keep the loaded packs, the filter and the selected pack.
class PacksViewModel extends ChangeNotifier {
  PacksViewModel({required this.repository});

  final PackRepository repository;

  PacksStatus _status = PacksStatus.loading;
  String? _errorMessage;
  List<QuestionPack> _packs = const <QuestionPack>[];
  PacksFilter _filter = PacksFilter.all;
  String? _selectedPackId;
  bool _disposed = false;

  PacksStatus get status => _status;
  String? get errorMessage => _errorMessage;
  PacksFilter get filter => _filter;
  String? get selectedPackId => _selectedPackId;

  /// Every loaded pack, whatever the filter.
  List<QuestionPack> get allPacks => _packs;

  /// Packs that match [filter], most recently updated first.
  List<QuestionPack> get visiblePacks => switch (_filter) {
    PacksFilter.all => _packs,
    PacksFilter.mine => _packs.where((p) => !p.isImported).toList(),
    PacksFilter.imported => _packs.where((p) => p.isImported).toList(),
  };

  /// The selected pack if it is visible, otherwise the first visible pack.
  /// The wide layout shows it in the detail pane.
  QuestionPack? get selectedPack {
    final visible = visiblePacks;
    if (visible.isEmpty) return null;
    for (final pack in visible) {
      if (pack.id == _selectedPackId) return pack;
    }
    return visible.first;
  }

  /// Any loaded pack by id, or null.
  QuestionPack? packById(String id) {
    for (final pack in _packs) {
      if (pack.id == id) return pack;
    }
    return null;
  }

  /// Loads the packs. Pass [selectId] to select a pack once loaded.
  Future<void> load({String? selectId}) async {
    _status = PacksStatus.loading;
    _errorMessage = null;
    if (selectId != null) _selectedPackId = selectId;
    _notify();
    try {
      _packs = await repository.list();
      _status = PacksStatus.ready;
    } on Object catch (error) {
      _status = PacksStatus.error;
      _errorMessage = AppException.fromStorageError(error).message;
    }
    _notify();
  }

  void setFilter(PacksFilter filter) {
    if (_filter == filter) return;
    _filter = filter;
    _notify();
  }

  void select(String packId) {
    if (_selectedPackId == packId) return;
    _selectedPackId = packId;
    _notify();
  }

  /// Deletes the pack. Throws an [AppException] if it fails.
  Future<void> delete(String packId) async {
    try {
      await repository.delete(packId);
    } on Object catch (error) {
      throw AppException.fromStorageError(error);
    }
    _packs = _packs.where((p) => p.id != packId).toList();
    if (_selectedPackId == packId) _selectedPackId = null;
    _notify();
  }

  /// Shares the pack and returns its share code. Throws an [AppException]
  /// if it fails.
  Future<String> share(String packId) async {
    final String code;
    try {
      code = await repository.share(packId);
    } on Object catch (error) {
      throw AppException.fromError(error);
    }
    _packs = <QuestionPack>[
      for (final pack in _packs)
        pack.id == packId ? pack.copyWith(shareCode: code) : pack,
    ];
    _notify();
    return code;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
