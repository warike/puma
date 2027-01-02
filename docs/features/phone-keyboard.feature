Feature: The Puma keyboard on the iPhone and the iPad
  The keyboard asks and the app listens: the sound stays in the app, and the keyboard only puts in the text it asked for.

  Scenario: One globe and one mic
    Then the keyboard shows its own globe only where iOS draws none under it
    And it tells iOS it has its own dictation key

  Scenario: The mic starts a dictation
    Given Puma is ready
    When the person taps the round mic
    Then Puma listens and the keyboard shows the live words

  Scenario: A second tap starts nothing
    Given a dictation is open
    When the person taps the mic again
    Then the same dictation goes on

  Scenario: The tick puts the text in the field, once
    When the person taps the tick
    Then the text is in the field and kept as a note
    And asking again puts nothing more in
    And the mic is back at once, ready until the time Puma last said, or, past it, a tap opens Puma

  Scenario: The cross throws it away
    When the person taps the cross
    Then nothing is put in and nothing is kept
    And the keyboard shows ready at once

  Scenario: The microphone goes away
    Given a dictation is open
    When a call, Siri or an alarm takes the microphone, or a headset goes and no other input comes
    Then what was heard so far goes in the field, as when the person taps the tick

  Scenario: A dictation ends with its keyboard
    Given a dictation is open
    When its keyboard goes away, or stops saying it is there for 5 seconds
    Then the dictation is thrown away and nothing is kept

  Scenario: Puma is not listening
    Given Puma has not answered for 5 seconds
    When the person taps the mic
    Then Puma opens, and the system's back link returns to the app they typed in

  Scenario: The first tap asks for the microphone
    Given Puma has never asked for the microphone
    When the person taps the mic and Puma opens
    Then Puma asks for the microphone, and once it is allowed the keyboard says "Ready until"
    And Puma stays ready for the time chosen in Settings, as after the Dictation page's round button

  Scenario: Another link only wakes Puma
    When Puma is opened by any link but the keyboard's own
    Then Puma comes to the front, asks for nothing and makes nothing ready

  Scenario: No answer to a tap
    Given Puma looked ready
    When a tap gets no answer within a second
    Then Puma opens

  Scenario: The notetaker has the microphone
    Given the notetaker is running
    When the person taps the mic
    Then the keyboard says Puma is busy and starts nothing

  Scenario: Text is never lost
    Given the keyboard that asked is gone, or does not say it put the text in within a second
    Then the text is on the clipboard and Puma says "Copied. Paste to add it"

  Scenario: The letters are the system's
    Given the keyboard shows its letters
    Then the first letter typed is a capital and the next ones are small
    And shift, 123 and #+= show the other keys, and ABC brings back the small letters
    And a press counts in the room between two keys too

  Scenario: Nothing moves while Puma listens
    When the person taps the round mic
    Then the bars and the live words take the letters' place, on the same grey glass and at the same height
    And the words show at most their newest three lines, in larger type

  Scenario: A narrow black bar keeps the time
    Given the black bar shows the time and the words after it
    When the bar is too narrow for both
    Then the words go whole and the time stays, never a word cut short
