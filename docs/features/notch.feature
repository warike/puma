Feature: The notch
  Chosen in Settings, instead of the pill at the side. Solid black, one shape with the notch, on top of every app.
  It grows and shrinks like liquid.

  Scenario: At rest
    Given nothing is recorded
    Then a microphone stands left of the camera and a record sign right of it
    And a click on one starts a dictation, and on the other the notetaker

  Scenario: Pointing at it opens the choices
    When the pointer goes onto the island
    Then it hangs down like a soft hat with the icons of Dictate, Notes, Show app and Notetaker
    And the microphone and the record sign travel there from their places beside the camera
    When the pointer leaves, even while it keeps moving
    Then it folds away at once

  Scenario: The bump follows the pointer
    Given the island is open
    When the pointer goes to an icon
    Then the bump slides to it, the icon sinks into it, and its name stands above it
    And the other icons show no name

  Scenario: Every icon keeps its room
    Given the island at rest, or open with the bump under any icon or anywhere between
    Then each icon stands at least 8 points from the curve of the shape
    And the icons stay 50 points apart
    And while something is recorded the round buttons beside the camera stand 8 points from the top of the screen and the curve

  Scenario: A screen that sleeps
    Given the display sleeps
    When the island changes
    Then the shape takes its new form at once, without waiting for the display to wake

  Scenario: It never takes the keyboard
    Given the person types in another app
    When the island changes or is clicked
    Then the other app keeps the keyboard

  Scenario: A Mac without a notch
    Then the island hangs from the top edge of the screen in the same shape

  Scenario: What is said
    Given the notetaker runs and its note is not open
    When the pointer goes onto the island
    Then what is said hangs under the camera, once there is something to read: 20 words
