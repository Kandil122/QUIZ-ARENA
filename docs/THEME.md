# Quiz Arena Theme Guide

## Source

The app theme is defined in `lib/core/theme/app_theme.dart`.
The theme uses a blue-violet seed colour and separate light and dark `ColorScheme` values.

## Reading theme values in widgets

### Colours

Use `Theme.of(context).colorScheme`:

```dart
final colors = Theme.of(context).colorScheme;
Container(color: colors.surface);
Text('Answer', style: Theme.of(context).textTheme.titleMedium);
```

Do not use `Colors.*`, `Color(0x...)`, or `Color.fromARGB(...)` inside feature widgets.

### Text styles

Use the Material 3 `textTheme`:

```dart
Text('Quiz Arena', style: Theme.of(context).textTheme.headlineSmall);
Text('Choose an answer', style: Theme.of(context).textTheme.bodyLarge);
```

Do not create a literal `TextStyle(...)` inside `lib/features/`.

### Spacing and radii

Read spacing and radii extensions from `Theme.of(context)`:

```dart
final spacing = Theme.of(context).extension<AppSpacing>()!;
final radii = Theme.of(context).extension<AppRadii>()!;

Padding(
  padding: EdgeInsets.all(spacing.md),
  child: DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radii.md),
    ),
  ),
);
```

Available spacing tokens are `xs`, `sm`, `md`, `lg`, and `xl`.
Available radius tokens are `sm`, `md`, `lg`, and `xl`.

### Quiz states

Read quiz colours from `QuizColors`:

```dart
final quiz = Theme.of(context).extension<QuizColors>()!;
Container(
  color: quiz.correctSurface,
  child: Text('Correct', style: TextStyle(color: quiz.correct)),
);
```

For quiz state text, use the quiz extension's foreground and surface values.
Correct/wrong states should also include a checkmark/cross or a written label, not colour alone.

## Switching themes

`QuizArenaApp` accepts `themeMode` and supports `ThemeMode.light`, `ThemeMode.dark`, and `ThemeMode.system`.
System mode follows the device setting by default.
