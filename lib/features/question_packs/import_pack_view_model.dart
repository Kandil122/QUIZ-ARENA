import 'package:flutter/widgets.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/question_pack.dart';
import '../../domain/repositories/pack_repository.dart';

enum ImportPackStatus { idle, importing, imported, error }

/// State of the import-by-code screen. Owner: Member C (C-04).
///
/// Provided above the screen by the route, so the typed code and the
/// result survive rotation.
class ImportPackViewModel extends ChangeNotifier {
  ImportPackViewModel({required this.repository}) {
    code.addListener(_onCodeChanged);
  }

  final PackRepository repository;

  /// Share codes are 6 characters from this alphabet (docs/FIRESTORE.md):
  /// no 0/O or 1/I/L, so they are easy to read out.
  static const String codeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static const int codeLength = 6;

  final TextEditingController code = TextEditingController();

  ImportPackStatus _status = ImportPackStatus.idle;
  String? _errorMessage;
  QuestionPack? _imported;
  bool _disposed = false;

  ImportPackStatus get status => _status;
  String? get errorMessage => _errorMessage;

  /// The pack saved by the last successful import.
  QuestionPack? get imported => _imported;

  bool get isImporting => _status == ImportPackStatus.importing;

  String get normalisedCode => code.text.trim().toUpperCase();

  bool get isCodeComplete =>
      normalisedCode.length == codeLength &&
      normalisedCode.split('').every(codeAlphabet.contains);

  bool get canImport => isCodeComplete && !isImporting;

  /// Imports the pack with the typed code and saves it on this device.
  Future<void> importPack() async {
    if (!canImport) return;
    _status = ImportPackStatus.importing;
    _errorMessage = null;
    _notify();
    try {
      _imported = await repository.importByCode(normalisedCode);
      _status = ImportPackStatus.imported;
    } on Object catch (error) {
      _status = ImportPackStatus.error;
      _errorMessage = AppException.fromError(error).message;
    }
    _notify();
  }

  /// Clears the code and the last result to import another pack.
  void reset() {
    _imported = null;
    _status = ImportPackStatus.idle;
    _errorMessage = null;
    code.clear();
    _notify();
  }

  void _onCodeChanged() {
    // A new code hides the error about the old one.
    if (_status == ImportPackStatus.error) {
      _status = ImportPackStatus.idle;
      _errorMessage = null;
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    code.dispose();
    super.dispose();
  }
}
