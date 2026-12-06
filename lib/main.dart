import 'package:flutter/material.dart';

import 'app/app.dart';

/// Entry point. Owner: Member A.
///
/// Later steps add environment config (A-07), Firebase (D-02),
/// the encrypted database (C-05) and dependency injection (A-03) here.
/// No feature code belongs in this file.
void main() {
  runApp(const QuizArenaApp());
}
