# Test plan

**Owner:** Everyone (one section per owner)

## D: Firebase & Social

### Security rules (D-17 #65)

Automated: `firebase/rules-test` runs 39 cases against the Firestore
emulator (see its README). They cover:

- **Own profile only:** only the owner creates or updates `profiles/{uid}`;
  a new profile starts at zero; the nickname never changes; counters only
  grow by one game at a time, within the game's limits.
- **Unique nicknames:** `nicknames/{lower}` is created only together with
  its profile, only while missing, and never changed or deleted.
- **Scores:** created once, by a registered owner, together with the
  profile update; never changed; read only by the owner. Guests upload
  nothing.
- **Weekly best:** must match a score of the same player and week, and can
  only go up.
- **Attempts cannot be overwritten:** one attempt per challenge, written
  only by the challenged friend together with the challenge's result.
- **Challenges:** only the two players read them; only the challenger
  creates one; only the friend completes it, once.
- **Shared packs:** registered players share, anyone signed in imports, a
  pack never changes.
- **`daily/{date}`:** created once, never updated or deleted.

### Two-emulator friend challenge (D-17 #65, D-15 #63)

Setup: two Android emulators (API 33+) with the same build, both online.

| # | Emulator | Step | Expected |
|---|---|---|---|
| 1 | 1 and 2 | Register two accounts, for example `PlayerOne` and `PlayerTwo`. Allow notifications when asked. | Both reach Home. |
| 2 | 1 | Play a solo game to the end. On Results tap **Challenge a friend**, type `PlayerTwo`, tap **Send challenge**. | "Challenge sent to PlayerTwo." Profile → Challenges → Sent shows it as **Waiting**. |
| 3 | 2 | Keep the app open or in the background. | A **"PlayerOne challenged you"** notification appears within a few seconds. |
| 4 | 2 | Tap the notification. | The challenge opens with **Your turn** and **Play challenge**. |
| 5 | 2 | Play the challenge to the end. | The questions and option order are the same as on emulator 1. The result comparison is shown. |
| 6 | 1 | Keep the app open or in the background. | A **"PlayerTwo played your challenge"** notification appears with the score. |
| 7 | 1 | Tap it. | The challenge opens with both results and the winner. |
| 8 | 2 | Open the same challenge and try to play it again. | Blocked: it is already completed. |
| 9 | 1 | Force-stop the app. On emulator 2 send a new challenge to `PlayerOne`. Tap the notification on emulator 1 after it arrives, or start the app. | The new challenge is announced once on start; tapping opens it after splash (cold start). |

### Notifications (D-15 #63)

| # | Step | Expected |
|---|---|---|
| 1 | Fresh install on API 33+, sign in, **Don't allow** notifications. | The app works normally; no notifications appear. |
| 2 | Settings → set the reminder 2 minutes ahead. Leave the app. | "Time for a quiz" appears at that time; tapping it opens the daily challenge. |
| 3 | Play a game yesterday (set the emulator date), then today before 20:00 do not play. | At 20:00 "Your N-day streak ends tonight"; tapping opens game setup. |
| 4 | Same as 3 but play a game today before 20:00. | No streak warning today. |

## C: Local Data & Offline

### Daily challenge (C-16 #123)

Automated:

- `test/data/daily_challenge_repository_impl_test.dart` (fake_cloud_firestore
  + SQLite): the first player creates `daily/{date}`; an existing set is
  used as it is; **creation race**: two phones that both saw no document
  end with one stored set and play the same questions; the set plays
  offline after one load; offline before any load throws `Network`; too
  few questions creates nothing; a new day gets a new set; only the last
  week is kept locally; `hasPlayedToday` counts only today's `daily`
  matches of that player.
- `test/features/daily_challenge_screen_test.dart`: the route plays the
  stored set; the finished game is saved with mode `daily`; opening it
  again the same day shows "You've played today's challenge"; offline
  before loading shows a friendly message with **Try again**.
- `firebase/rules-test`: `daily/{date}` is created once and never changed
  (D-17).

Manual, two emulators on the same day (same build, both online, both
signed in, the emulators' date and time zone the same):

| # | Emulator | Step | Expected |
|---|---|---|---|
| 1 | Firebase console | Delete `daily/{today}` if it exists. | No set for today. |
| 2 | 1 and 2 | On Home tap **Daily challenge** on both at about the same time. | Both open the first question. Firestore has exactly one `daily/{today}`. |
| 3 | 1 and 2 | Compare every question and the order of its options. | Identical on both emulators. |
| 4 | 1 | Play to the end. | Results show 10 questions; Profile history shows a **Daily challenge** game; the score reaches the leaderboard (or the pending badge when offline). |
| 5 | 1 | Tap **Daily challenge** again. | "You've played today's challenge" with **Back to Home**; no game starts. |
| 6 | 2 | Leave the challenge without finishing. Turn on airplane mode, open **Daily challenge** again. | The same set opens and plays offline. After finishing, the score is queued and uploads when back online. |
| 7 | 3 | On a third emulator that has never opened today's challenge, sign in online, then turn on airplane mode and tap **Daily challenge**. | "Connect to the internet once to load today's challenge. After that it plays offline." with **Try again**. |
| 8 | 1 | Set the emulator date to tomorrow and open **Daily challenge**. | A new set for the new date; playing is allowed again. |
