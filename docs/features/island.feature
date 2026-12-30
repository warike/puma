Feature: The island around the camera
  Solid black, one shape with the notch, on top of every app. It grows and shrinks like liquid.

  Scenario: At rest
    Given nothing is recorded
    Then a microphone stands left of the camera and a record sign right of it
    And a click on one starts a dictation, and on the other the notetaker

  Scenario: Pointing at it opens the choices
    When the pointer goes onto the island
    Then it shows Dictate, Notetaker, Notes and More
    When the pointer leaves
    Then it waits a moment before it folds away

  Scenario: It never takes the keyboard
    Given the person types in another app
    When the island changes or is clicked
    Then the other app keeps the keyboard

  Scenario: A Mac without a notch
    Then the island hangs from the top edge of the screen in the same shape
