Feature: Dictation
  Scenario: Hold the key and speak
    When the person holds fn, speaks, and lets go
    Then the text is pasted at the cursor and the old clipboard comes back
    And it is kept as a note

  Scenario: Puma may not paste
    Given Accessibility is not allowed
    Then the text stays on the clipboard and the island says so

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
    When the person presses Escape or clicks the cross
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
