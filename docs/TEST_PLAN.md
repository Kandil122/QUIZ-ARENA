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
