# ADR 0004: The person's shortcuts win over the defaults, which stay the fallback

Status: Accepted. Scenarios in `docs/features/shortcuts.feature`.

## Context

The keys were fixed in `MacShortcuts`: fn and Opt+D to dictate, Opt+M for the notetaker, Escape to cancel while dictating. While another dictation app runs, Puma leaves fn to it and takes Opt+Shift+M for the notetaker; without Accessibility there is no fn. People want to pick their own keys, and two new actions: paste and copy the last dictation.

A pick is a preference, so it must outlive an update, and an update must not lose the preferences already kept.

## Decision

1. **The shortcuts and their rules are values in PumaCore.** A `Shortcut` is its modifiers and a key: fn, or a key code with the name it had on the keyboard it was typed on. A `ShortcutMap` holds, for each action, what the person chose. What the defaults are, which keys are live, what each is called, and whether a new key may be added are pure functions of it, tested without a Mac. Only registering the keys, and reading the next key the person presses, are in `PumaAdapters`.
2. **Defaults stay as they were, and stay the fallback.** Push to talk: fn and Opt+D. Start Notetaker: Opt+M, or Opt+Shift+M while another dictation app runs. Cancel: Escape, only while dictating. Hands-free, Paste and Copy last transcript have no key until the person gives one; tapping the push-to-talk key is hands-free, as before. fn is live only with Accessibility and while no other dictation app runs.
3. **What the person picks wins.** An action the person changed uses their keys, never the default's. Only when none of them can be live, as fn without Accessibility, does it take the default's live keys that no other action uses, so dictation always has a key, and a text never says "Hold  and speak". So that those stay free, Push to talk and Start Notetaker left with fn alone keep their defaults as their own: no other action may take them, and the last key that is not fn cannot go while another action has them.
4. **A key is refused with its reason, and nothing changes.** A modifier alone; a key without Ctrl, Opt or Cmd, except F1 to F20, fn, and Escape for Cancel; a key of Puma's menus or of macOS; a key another action has; fn without Accessibility. A key macOS will not register is undone after the try, and said; Cancel's keys, taken only while dictating, are tried at once too. A key another action has while another dictation app runs, or while none does, is refused in both cases.
5. **Kept in the store the preferences are given.** One key, `shortcuts`: for each changed action, its keys in text. An action that is not there, or that cannot be read, has its defaults. Nothing else in the store is read or written differently, so an update keeps every choice made before.
6. **Listening for a key never leaves the keys off, or a dictation without keys.** While a field listens, the keys are off, so the key pressed goes to the field. It stops on Escape, on any way the sheet or Settings closes, and when Puma stops being the active app; then the keys are bound again. It first finishes a dictation that runs, keeping its words. A key held while the keys change is let go first, as before.
7. **Every place that names a key reads it from the map.** Settings, Home, Insights, the pill's names, the hint under the camera, and the menu bar, which also lists the actions with their keys. When the adapter binds again by itself, because a dictation app came or went or Accessibility was given, it says so, and they follow.

## Consequences

- At most two keys for each action: the sheet has a plus and a bin, and no more.
- Puma's own menu keys can never be taken: a test reads every key of the menu bar and expects it in the list of refused keys.
- macOS may accept a key it also uses itself; the known ones are on the refused list.
- Paste last transcript that cannot type leaves the text on the clipboard and says so, as a dictation does.

## Gates

| Gate | Checked by |
|---|---|
| Defaults, fallback, live keys, names, refused keys | `ShortcutTests` in PumaCoreTests |
| Kept and read back; an old store and a broken value read as defaults | `ShortcutTests` in PumaUITests |
| Listening ends however the sheet closes, and finishes a dictation first; names follow a rebinding | `ShortcutTests` in PumaUITests |
| Every button of the sheet, in each of its states | `ButtonTests` |
| The menu bar's keys can never be picked | `ShortcutTests.everyKeyOfTheMenusIsRefused` in PumaUITests |
| The row, the sheet, a refused key, the saved message, the pill with a changed key, light and dark | `make walk` |

## Revisions

- 2027-01-01, Accepted. Forks decided by the code that was there: the store and its reading of a missing key (`Preferences.swift`), the fallback and the release of a held key (`MacShortcuts.swift`), Escape only while dictating (`DictationModel.swift`), tap as hands-free (`DictationKey.swift`), a sheet over a sheet (`SheetLayer`). Defaults chosen by the build: no key for the new actions, two keys at most, listening finishes a dictation. A challenge added decisions 3, 6's ways out, and 7's rebinding.
