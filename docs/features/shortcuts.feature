Feature: Shortcuts the person can change
  Background:
    Given Settings is open on General

  Scenario: The row says the key
    Then the Shortcuts row says only "Hold fn and speak" with a Change button, the sheet saying the rest
    And with another push-to-talk key in use instead of fn, such as Opt+D, it says "Hold Opt+D and speak"
    When the person clicks Change
    Then the Shortcuts sheet shows Push to talk, Hands-free, Start Notetaker, Cancel, Paste last transcript and Copy last transcript, each with its keys drawn as caps

  Scenario: The defaults are the keys of before
    Then Push to talk is fn and Opt+D, Start Notetaker is Opt+M and Cancel is Esc
    And Hands-free, Paste and Copy last transcript have no key
    And a tap of the push-to-talk key is hands-free, as before

  Scenario: Change a key
    When the person clicks the pencil of a key, whose tooltip says "Edit shortcut", and presses Ctrl+Opt+N
    Then the key is Ctrl+Opt+N at once, and a success toast says "Shortcut saved" over the sheet
    And the pill, the notch, Settings, Home, Insights and the menu bar name the new key

  Scenario: A second key, and one less
    When the person clicks the plus and presses a key
    Then the action has two keys, and no plus
    When the person clicks the bin of one
    Then it is gone; Push to talk and Start Notetaker always keep one

  Scenario: A key that cannot be had
    When the person presses a key another action has, a modifier alone, a letter without Ctrl, Opt or Cmd, a key of macOS or of Puma's menus, or fn while Puma may not read it
    Then the field says why under it, and nothing changes
    When macOS does not give Puma the key
    Then the change is undone, and the field says so

  Scenario: Escape while a field listens
    When the person clicks the pencil and presses Escape, or closes the sheet, or Settings, or leaves Puma
    Then the field stops listening, nothing changes, and the keys work again

  Scenario: A key held while the keys change
    Given a dictation runs
    When the person clicks a pencil
    Then the dictation finishes and keeps what was said

  Scenario: Another dictation app
    Given Start Notetaker has its default
    When another dictation app starts
    Then Puma leaves fn to it, Start Notetaker is Opt+Shift+M, and every place that names a key says so
    But a key the person chose stays theirs

  Scenario: The pick outlives an update
    Given the person chose keys
    When Puma is updated or opened again
    Then the keys are theirs, and every other choice is as it was

  Scenario: Reset to default
    When the person clicks Reset to default
    Then every action has its default keys again

  Scenario: Paste or copy the last dictation
    Given the person gave Paste last transcript a key
    When they press it
    Then the last dictation is pasted where they type; Copy last transcript puts it on the clipboard, and a success toast says "Copied"
    And with no dictation yet a toast says so

  Scenario: Paste last transcript where Puma may not paste
    Given Accessibility is not allowed
    When the person presses the key of Paste last transcript
    Then the last dictation stays on the clipboard and nothing is pasted
    And a warning toast says Puma can't paste yet, with Turn on, as after a dictation
