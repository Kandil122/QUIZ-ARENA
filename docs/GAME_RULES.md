# Game Rules (B-01)

Owner: Member B. Changes after Day 2 need a `contract-change` PR approved by all 4 members.

## 1. Scoring

| Item | Rule |
|---|---|
| Base points | easy = 10, medium = 20, hard = 30 |
| Time bonus | `ceil(base * secondsLeft / totalSeconds * 0.5)` (max +50% of base, 0 when time is out) |
| Streak bonus | `min(2 * streakBefore, 10)`, where `streakBefore` = consecutive correct answers before this one |
| Total for a correct answer | `base + timeBonus + streakBonus` |
| Wrong answer | 0 points, streak resets to 0 |
| Timeout | counts as wrong: 0 points, streak resets to 0 |

## 2. Lifelines (per player, once per game)

| Lifeline | Rule |
|---|---|
| 50/50 | Removes exactly two wrong options, never the correct one. Does not change the points of the question. Usable once per game per player. |
| Skip | Replaces the current question with a different one from the spare questions. The skipped question gives 0 points, does not count as wrong, and the streak is kept. The timer restarts for the new question. Usable once per game per player. If no spare question is left, the Skip button is disabled. |

## 3. Timer

- Default 20 seconds per question (`GameConfig.timePerQuestionSec`).
- The session stores a `deadline` timestamp. The UI only shows `deadline - now`, so rotation never resets the timer.
- When the app goes to background the timer keeps running (the deadline does not move).

## 4. Pass-and-play

- 2 to 4 players with unique, non-empty names (case-insensitive).
- Players answer in turn. Each player has own score, streak and lifelines.
- Winner = highest total. Tie = shared win (both shown as winners).

## 5. State machine

`setup -> playing -> finished`. Any other jump throws an error. `finished` is reached right after the last question is answered, skipped or timed out.

## 6. Worked examples (these become unit tests)

| # | Case | Calculation | Result |
|---|---|---|---|
| 1 | medium, correct, 10 of 20 s left, streakBefore 3 | base 20, timeBonus ceil(20*10/20*0.5)=5, streakBonus min(6,10)=6 | 31 |
| 2 | easy, correct, 20 of 20 s left, streakBefore 0 | base 10, timeBonus 5, streakBonus 0 | 15 |
| 3 | hard, correct, 0 s left, streakBefore 7 | base 30, timeBonus 0, streakBonus min(14,10)=10 | 40 |
| 4 | medium, wrong, streakBefore 4 | 0 points, streak becomes 0 | 0 |
| 5 | hard, correct after using 50/50, 20 of 20 s left, streakBefore 0 | base 30 (50/50 does not change points), timeBonus ceil(30*0.5)=15 | 45 |
| 6 | skip with streakBefore 5 | skipped question: 0 points, streak stays 5; a different question is shown and answered normally | 0 for the skipped question |

## 7. Model field lists

**GameConfig**: mode (solo / passAndPlay / challenge / pack), categoryId?, difficulty?, amount (5-50), playerNames (1-4), timePerQuestionSec, packId?, challengeId?

**GameState**: enum setup / playing / finished

**GameSession**: state, questions, currentIndex, per-player: score, streak, fiftyFiftyLeft, skipLeft; deadline (timestamp); currentPlayerIndex; spareQuestions (extra questions used by Skip, one per player)

**ScoreBreakdown**: base, timeBonus, streakBonus, total
