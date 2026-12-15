# Notifications

**Owner:** Member D (Firebase & Social) · **Issues:** #63 (D-15), #117–#120

Quiz Arena posts four local notifications. Spark has no Cloud Functions,
so nothing is pushed from a server: every notification is posted on the
phone with `flutter_local_notifications`, either from a Firestore listener
or from a schedule.

| Notification | Posted when | Tapping opens |
|---|---|---|
| **Challenge received** | A new `pending` challenge appears in the incoming listener (`toUid == me`) | `/challenges/{id}`: the challenge with its **Play** button |
| **Result ready** | A sent challenge (`fromUid == me`) turns `completed` | `/challenges/{id}`: both results and who won |
| **Daily reminder** | Every day at the time set in Settings (default 09:00) | `/game/daily`: the daily challenge |
| **Streak warning** | 20:00 on a day the player has not played yet and played yesterday | `/game/setup`: start a quick game |

## How it works

- `lib/services/notifications/`
  - `notification_service.dart`: plugin setup and the Android 13+ permission.
  - `challenge_notifier.dart`: the two challenge notifications.
  - `reminder_scheduler.dart`: daily reminder and streak warning.
  - `notification_payload.dart` / `notification_routes.dart`: the payload
    (`challenge_received:{id}`, `result_ready:{id}`, `daily_reminder`,
    `streak_warning`) and the payload → route mapper.
  - `notification_host.dart`: connects all of the above to the running app.
- **Permission:** asked once a player is signed in, never over splash or
  sign-in. If it is denied the app works normally and posts nothing; it is
  not asked again in the same run.
- **Each challenge is announced once.** The ids already announced are kept
  on the phone. A challenge that arrived while the app was closed is
  announced on the next start. On a player's first start on a phone,
  challenges already there are not announced.
- **Streak warning:** moved after every finished game, so it stays quiet on
  a day the player already played (D-18 `playedToday`). Same day: next
  warning tomorrow at 20:00. Streak already broken: no warning.
- **Deep links:** a tap while the app runs opens the screen at once. A tap
  that starts the app (cold start) opens the screen after splash, on top of
  Home; if the player is signed out, after they sign in.

## Manual test (two emulators)

See `docs/TEST_PLAN.md`, "Two-emulator friend challenge".

## Known bugs and limitations

1. **Challenge notifications need the app process.** With no server push,
   "challenge received" and "result ready" come from Firestore listeners
   that only run while the app is open or in the background. When the app
   is fully closed, they are posted the next time it starts.
2. **Scheduled times can be a few minutes late.** Android 14+ does not grant
   exact alarms by default. Then the daily reminder and streak warning use
   inexact alarms, which Android may delay to save battery.
3. **The streak warning only knows about games on this phone.** A game
   played on another phone with the same account does not move it.
4. **Denied permission.** After two refusals Android stops showing the
   dialog; the player has to allow notifications in the system settings.
5. **Time zones.** Days and times are the phone's local time; see
   `FIRESTORE.md`, section 6.
