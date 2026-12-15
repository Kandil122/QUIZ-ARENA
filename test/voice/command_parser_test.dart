import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/services/voice/command_parser.dart';

void main() {
  late List<String> done;
  late List<VoiceCommand> commands;

  setUp(() {
    done = <String>[];
    commands = <VoiceCommand>[
      VoiceCommand(
        phrases: const <String>['play solo', 'solo'],
        action: () => done.add('solo'),
      ),
      VoiceCommand(
        phrases: const <String>['pass and play'],
        action: () => done.add('pass'),
      ),
      VoiceCommand(
        phrases: const <String>['Entertainment: Video Games'],
        action: () => done.add('games'),
      ),
      VoiceCommand(
        phrases: const <String>['home'],
        action: () => done.add('home'),
      ),
    ];
  });

  test('finds the command from its first phrase', () {
    final command = findCommand('play solo', commands);
    expect(command, isNotNull);
    command!.action();
    expect(done, <String>['solo']);
  });

  test('finds the command from its second phrase', () {
    findCommand('solo', commands)!.action();
    expect(done, <String>['solo']);
  });

  test('ignores capital letters and signs', () {
    findCommand('Pass and play!', commands)!.action();
    expect(done, <String>['pass']);
  });

  test('finds the phrase inside a longer sentence', () {
    findCommand('please take me home now', commands)!.action();
    expect(done, <String>['home']);
  });

  test('a part of the phrase is enough', () {
    findCommand('video games', commands)!.action();
    expect(done, <String>['games']);
  });

  test('gives null for something that is not a command', () {
    expect(findCommand('open the window', commands), isNull);
  });

  test('gives null for empty speech', () {
    expect(findCommand('', commands), isNull);
  });

  test('gives null when there are no commands', () {
    expect(findCommand('home', const <VoiceCommand>[]), isNull);
  });

  test('does not run a command by itself', () {
    findCommand('home', commands);
    expect(done, isEmpty);
  });
}
