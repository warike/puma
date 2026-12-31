Feature: A microphone is connected
  Which microphone Puma listens to is chosen in Settings. This asks at the moment it matters.

  Scenario: Headphones are connected
    Given nothing is recorded and no other card shows
    When the person connects a microphone, over Bluetooth or with a cable
    Then a card says which one was detected and asks whether to use it for Puma
    And a ring around its cross runs out in fifteen seconds, and then the card closes
    And while the pointer is on the card it stays

  Scenario: Switch
    When the person clicks Switch
    Then dictation and the notetaker listen to the new microphone, and Settings shows it
    And when it is disconnected they listen to the one macOS uses

  Scenario: Don't Switch
    When the person clicks Don't Switch
    Then dictation and the notetaker keep listening to the microphone they used, also when macOS went over to the new one

  Scenario: No answer
    When the person clicks the cross, or the time runs out, or the microphone is disconnected again
    Then the card closes and no setting changes

  Scenario: Nothing to ask
    Given the microphone is the one already chosen in Settings
    Or it was away for less than a minute
    Or it is a phone nearby, the Mac's own, or one that another app made up
    Then no card shows
