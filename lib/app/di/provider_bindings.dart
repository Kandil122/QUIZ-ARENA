import 'package:flutter/foundation.dart';
import 'package:provider/single_child_widget.dart';

@immutable
class ProviderBindings {
  ProviderBindings({
    required List<SingleChildWidget> fakes,
    required List<SingleChildWidget> real,
  }) : fakes = List<SingleChildWidget>.unmodifiable(fakes),
       real = List<SingleChildWidget>.unmodifiable(real);

  const ProviderBindings.empty()
    : fakes = const <SingleChildWidget>[],
      real = const <SingleChildWidget>[];

  final List<SingleChildWidget> fakes;
  final List<SingleChildWidget> real;

  List<SingleChildWidget> select({required bool useFakes}) =>
      useFakes ? fakes : real;
}
