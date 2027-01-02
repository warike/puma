Feature: The Dictation page and its Settings on the iPhone and the iPad
  Every dictation by day, and the one round button that makes Puma ready for the Puma keyboard. Opening Puma never
  turns the microphone on.

  Scenario: Every dictation, by day
    When the person opens the Dictation tab
    Then the header has Settings on the left, "Dictation" in the middle and Search on the right
    And the dictations stand a day at a time on white cards on the page's warm grey, the newest first, each with all its words and its time under them
    And the chosen tab is in Puma's ink, not the system's blue
    And on the iPad they are one column in the middle

  Scenario: Opening Puma makes nothing ready
    When the person opens Puma, comes back to it, or opens it by any link but the keyboard's own
    Then the microphone stays off and the keyboard's next tap opens Puma

  Scenario: The round button makes Puma ready
    When the person taps the round microphone where the Notetaker has its record button
    Then Puma asks for the microphone if it never has, or opens Settings if it was refused, and is not ready then
    And Puma is ready for the time chosen in Settings, and the keyboard can start a dictation from any app
    And a black bar says "Puma is ready" and the minutes left, in the button's place, covering nothing
    And just made ready for 5 minutes it says 5 min, not 6, and a minute later 4
    And the round ✕ at the bar's end ends the ready time, and the microphone goes off; a dictation already under way goes on
    And a tap elsewhere on the bar does nothing

  Scenario: The keyboard's own link makes Puma ready too
    When the keyboard's mic opens Puma
    Then Puma is ready, as after the round button

  Scenario: Search
    When the person taps Search and types some words
    Then the system's field shows, only after Search is tapped, its cursor in Puma's ink as the tabs are
    And only the dictations with those words show, and Cancel shows them all again and hides the field

  Scenario: Settings
    When the person taps Settings
    Then Settings open on Puma's own page and cards, under small headings, with iOS's back button, and the tabs go away
    And in dark the cards show their edges

  Scenario: Ready in the background
    When the person taps "Ready in the background"
    Then the system's menu offers For one dictation, 5 minutes, 15 minutes, 1 hour and Until I stop it, 5 minutes at first
    And the choice shows with the up and down arrows once
    And For one dictation ends the ready time as a dictation ends, Until I stop it keeps Puma ready until the bar's ✕
    And with Until I stop it the keyboard says "Ready", with no time

  Scenario: A headset keeps its sound
    Given AirPods or another headset are in
    When Puma is only ready
    Then Puma holds the phone's own microphone, without the call link that turns the headset's sound to call quality
    And a recording uses the phone's own microphone too, unless the person turned "Built-in microphone" off
    And when a recording takes or leaves the headset's microphone, Puma opens the input again at the new route and stays ready
