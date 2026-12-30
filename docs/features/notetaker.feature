Feature: Notetaker
  Scenario: A call is noticed
    When another app starts to use the microphone for a call
    Then the island offers Start Notetaker for fifteen seconds
    And does nothing unless it is clicked

  Scenario: You and Them
    Given the notetaker is running
    Then what the microphone hears is You and what the Mac plays is Them
    And words that may still change are lighter

  Scenario: A call on loudspeaker
    Given the microphone hears the call too
    Then what the others say is written down once

  Scenario: The call ends
    When the call ends or the person clicks the red square
    Then the island offers Resume for seven seconds
    And Resume goes on in the same note

  Scenario: Quitting
    When Puma quits during a recording
    Then what was said is written down first
