Feature: The pill at the side
  Where the controls are unless the person chooses the notch in Settings. It shows and does the same.

  Scenario: At rest
    Given nothing is recorded
    Then a thin black mark stands at the side of the screen

  Scenario: Pointing at it
    When the pointer goes onto the mark
    Then the mark grows into three buttons: dictate, notetaker and notes, each a moment after the one above, with a small swing
    And the button under the pointer shows its name and its key beside it, sliding out from behind the button
    And when the pointer moves to another button the name travels there quickly instead of blinking, its words and its label as one, and the button lights up with it
    And its words never show outside the label, only one name is out at a time, and the label is as wide as its words
    And after the pointer runs over all three buttons and back, the name of the last one stands beside it, with none on the way
    And when the pointer leaves, even while it keeps moving, everything shuts at once
    And with Reduce Motion on, the buttons and the name only fade
    And each icon stands at least 8 points from the edge of its button

  Scenario: While recording
    Then the pill is a capsule with moving bars
    And a dictation has a cross and a tick, and the notetaker a square and an arrow to the note
    And each of them stands at least 8 points from the edge of the capsule
    And pointing at the notetaker's capsule shows what is said beside it, once there is something to read: 20 words

  Scenario: Beside the pill
    Given the pill at the left or at the right
    Then the words, a hint or a name beside it stand as close to it as the names of its buttons, 4 points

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
