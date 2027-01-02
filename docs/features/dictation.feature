Feature: Dictation
  Scenario: Hold the key and speak
    When the person holds fn, or the key chosen for Push to talk, speaks, and lets go
    Then the text is pasted at the cursor and the old clipboard comes back
    And it is kept as a note

  Scenario: Puma pastes and says nothing
    Given Accessibility is allowed
    When the person holds fn, Option and D, or any other key, speaks, and lets go
    Then Cmd+V is pressed with no other key, once the keys of the shortcut are up
    And the island shows no words about it

  Scenario: Puma may not paste
    Given Accessibility is not allowed
    Then the text stays on the clipboard and nothing is pasted
    And a warning toast says Puma can't paste yet, "Your words are on the clipboard.", with Turn on, which opens Accessibility in System Settings
    And General in Settings has a line to turn it on, until it is allowed
    And coming back to Puma after allowing it takes the toast and the line away

  Scenario: Tap to start, tap to finish
    When the person taps fn, speaks, and taps fn again
    Then the text is pasted at the cursor

  Scenario: Another dictation app uses fn
    Given a known dictation app is running
    Then Puma leaves fn to it and listens to Option and D

  Scenario: The words come soon after letting go
    When the person lets go
    Then the text is the words heard while they spoke, with the sentence still open read again to its end
    And that is so only when the check of the first minute heard the language they were heard in, and no language outside the chosen
    But when either check heard another language, all of it is read again, as a call is

  Scenario: Cancel
    When the person presses Escape, or the key chosen for Cancel, or clicks the cross
    Then nothing is pasted and nothing is kept

  Scenario: Live text
    Given Live text is on in Settings
    Then the words stand under the camera, or beside the pill, while the person speaks
    And nothing stands there before the first words: the moving bars already say Puma listens
    And until then the pointer on it shows the key that finishes, as without Live text

  Scenario: A language that was not chosen
    Given only English is chosen
    When the person speaks Dutch
    Then it is written down in Dutch
    And the island asks whether to add Dutch
