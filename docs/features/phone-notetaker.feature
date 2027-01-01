Feature: Puma on the iPhone and the iPad
  One screen: the notes, and one big button. The sound never leaves the phone and is never kept.

  Scenario: One button starts the notetaker
    When the person opens Puma and presses Start Notetaker
    Then the words stand on the screen as they are heard, over the pill with its time and stop

  Scenario: A finished note
    When the person presses stop
    Then the note opens with what was said
    And the phone's own model writes its title and summary, when it has one

  Scenario: What the keyboard may do
    Then the notes say "Full Access lets the keyboard talk to Puma. Nothing leaves this phone."

  Scenario: A phone call
    Then the big button says "Hears the room, not the other side of a phone call."

  Scenario: Ready for the keyboard
    When Puma has been opened
    Then the Puma keyboard says "Ready until" a time five minutes on, and its mic starts a dictation from any app

  Scenario: The Puma keyboard keeps its height
    Then the keyboard is as tall ready, recording, after the text, and while Puma is not listening
    And the words over the pill have the pill's two edges
