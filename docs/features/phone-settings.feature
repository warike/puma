Feature: Settings and the first start on the iPhone and the iPad
  The parts Settings, the welcome steps and the pages are built from. The Mac's Settings look as they did.

  Scenario: A row of Settings a finger can press
    Given Settings on the iPhone or the iPad
    Then each row is at least as tall as a finger's target, and grows with the person's text size
    And the rows of a group stand on a card whose edge shows in light and in dark

  Scenario: A choice is the system's own menu
    When the person taps a row's choice, as "5 minutes"
    Then the system's menu opens with the choices, the chosen one ticked
    And the choice shows in grey with the up and down arrows once, never twice
    And a choice of many, as the languages, stays open for the next tick

  Scenario: A row that leads somewhere
    Given a row that opens a page of its own, as Calendar "Allowed"
    Then the whole row is one button, with its value and an arrow at its end

  Scenario: The system's parts, asked for by Puma's own
    Then a note's pages are the system's segmented tabs, search is the system's field, and a sheet is the system's sheet
    And the iPad shows the list and the chosen note side by side, with the list's own search field
    And a page that takes the whole screen hides the tabs at the foot while it is open

  Scenario: The first start, once
    When Puma starts for the first time
    Then it shows four steps: the microphone, add the Puma keyboard, Allow Full Access, and a try
    And it begins at the first step whose permission is missing: at the microphone until it is allowed
    And it passes the keyboard's steps only when the keyboard talked to Puma in the last 10 minutes, never from ahead, since its old file
      stays when Full Access is turned off
    And "Allow the microphone" asks for it, "Open Settings" opens Puma's page in Settings, and Done ends it for good
    And the Full Access step says "Full Access lets the keyboard talk to Puma. Nothing leaves this phone."
    And when iOS closes Puma in the middle, as it may when something changes in its Settings, Puma opens again on the
      same step, or further on when what the step asks for came true meanwhile

  Scenario: A welcome step
    When Puma starts for the first time
    Then each step shows a glyph on a round tile, a title, a few words, a picture, one wide button and the dots of the steps
    And every step but the last has Skip in the corner
    And VoiceOver reads the dots as "Page 2 of 4", and the dark dot moves at once with Reduce Motion on
    And what does not fit a large text size scrolls

  Scenario: The picture of a switch
    Given the step that asks to turn on the Puma keyboard, or Allow Full Access
    Then a picture of the system's Settings shows that switch on, in the system's green
    And a finger cannot turn it off, and VoiceOver reads "Picture of Settings: under Keyboards, Puma is on"
