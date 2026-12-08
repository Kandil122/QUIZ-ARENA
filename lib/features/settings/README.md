# lib/features/settings/

**Owner:** A

`SettingsTab` is a reusable view for theme mode, voice narration and reminder
time. `SettingsViewModel` persists changes through the core settings
repository and applies changes immediately. The Profile route embeds it as a
tab alongside the profile overview; `/settings` remains available as a
standalone destination.
