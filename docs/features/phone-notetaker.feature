Feature: Puma on the iPhone and the iPad
  One screen: the notes, and one big button. The sound never leaves the phone and is never kept.

  Scenario: One button starts the notetaker
    When the person opens Puma and presses Start Notetaker
    Then the words stand on the screen as they are heard, over the pill with its time and stop

  Scenario: A finished note
    When the person presses stop
    Then the note opens with what was said
    And the phone's own model writes its title and summary, when it has one
    And until then, or without it, the note is headed by its first words

  Scenario: Back to the notes
    Given a note is open
    When the person presses iOS's own back button
    Then the notes show again

  Scenario: What the keyboard may do
    Given the Puma keyboard has not talked to Puma yet
    Then the notes say "Full Access lets the keyboard talk to Puma. Nothing leaves this phone."
    And once the keyboard has talked to Puma, which it can only with Full Access, the line goes

  Scenario: A phone call
    Then the big button says "Hears the room, not the other side of a phone call."

  Scenario: Ready for the keyboard
    When Puma has been opened
    Then the Puma keyboard says "Ready until" a time five minutes on, and its mic starts a dictation from any app
    And the microphone goes at that time, or when a note that outlasts it ends
    And while the microphone is off (not allowed, would not open, or taken) the keyboard does not say "Ready until", and its mic opens Puma

  Scenario: The Puma keyboard keeps its height
    Then the keyboard is as tall ready, recording, after the text, and while Puma is not listening
    And the words over the pill have the pill's two edges
