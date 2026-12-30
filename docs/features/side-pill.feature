Feature: The pill at the side
  Where the controls are unless the person chooses the notch in Settings. It shows and does the same.

  Scenario: At rest
    Given nothing is recorded
    Then a thin black mark stands at the side of the screen

  Scenario: Pointing at it
    When the pointer goes onto the mark
    Then it becomes three buttons: dictate, notetaker and notes
    And the button under the pointer shows its name and its key beside it

  Scenario: While recording
    Then the pill is a capsule with moving bars
    And a dictation has a cross and a tick, and the notetaker a square and an arrow to the note

  Scenario: Cards
    When there is an offer or a question
    Then it stands in the place of the pill until it is answered or gone

  Scenario: Dragging
    When the person drags the pill
    Then it stays at that height, at the nearest side of the screen
    And nothing was clicked

  Scenario: Another dictation app
    Given a known dictation app is running and the pill was never dragged
    Then the pill stands at the right, clear of the other one
