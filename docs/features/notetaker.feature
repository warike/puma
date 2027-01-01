Feature: Notetaker
  Scenario: A call is noticed
    When another app uses the microphone and plays sound for two seconds
    Then the island offers Start Notetaker for fifteen seconds
    And does nothing unless it is clicked

  Scenario: Muting is the same call
    Given the app of the call let go of the microphone
    When it takes the microphone again within a minute
    Then nothing new is offered
    And after a longer pause it is offered as a new call

  Scenario: Puma rests while no call can begin
    Given no app uses the microphone and plays sound at the same time
    Then Puma does not look again until macOS says an app started or stopped using sound

  Scenario: You and Them
    Given the notetaker is running
    Then what the microphone hears is You and what the Mac plays is Them
    And words that may still change are lighter

  Scenario: A call on loudspeaker
    Given the microphone hears the call too
    Then what the others say is written down once

  Scenario: The note is there when the call ends
    Given a call of any length
    When it ends
    Then its note shows its words within five seconds
    And the accurate pass read the call while it recorded, fifteen seconds behind the live words
    And a change of language heard later is read again from where it began, as far back as the last five minutes
    And a call of two hours keeps only the last five minutes of its sound while it records

  Scenario: The call ends
    When the app of the call is silent for ten seconds, or the person clicks the red square
    Then the island offers Resume for seven seconds
    And Resume goes on in the same note

  Scenario: Quitting
    When Puma quits during a recording
    Then what was said is written down first

  Scenario: A busy Mac
    Given the Mac is so busy that the sound arrives late
    Then every word is written down whole
    And when the microphone is swapped, the time it was away stays silent, so the sides stay together

  Scenario: A long call
    Given one side loses a moment of sound now and then, each too short to notice
    Then the moments it lost are filled with silence in its next pause, never in a word
    And after two hours both sides still keep time with each other
