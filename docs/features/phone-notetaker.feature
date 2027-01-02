Feature: Puma on the iPhone and the iPad
  The Notetaker: Settings, its name and Search in its bar; what comes up today; the notes, a day at a time, each on its
  white card on the page's warm grey; and the round record button that floats over them, where the list fades. The sound never leaves the phone and is
  never kept.

  Scenario: One button starts the notetaker
    When the person opens Puma and presses Start Notetaker
    Then the recording sheet rises over the notes, one surface, nearly solid where the words stand and glass at its edges
    And the words stand at its top, larger, as they are heard, "Listening…" until there are any
    And it says "Puma hears the room around you. Calls and meeting apps aren't captured." until that is closed, once
    And at its foot, after the people's glyph, "Ask the people in the room before you record them."
    And under it the black bar itself, full width: the bars, the time, "Recording", and the round Stop with the red square
    And the note stands first in the list, named "New note" until it has words, "Recording" in green
    And on the iPad the black bar does not show under the sheet: one of them at a time

  Scenario: The sheet pulls down into the black bar
    Given the recording sheet is up
    When the person pulls it down
    Then it goes into the same black bar over the tabs, with the bars, the time and the note's name, and the round Stop
    And a tap on the bar, or on the note's line, brings the sheet back

  Scenario: A finished note
    When the person presses stop, on the sheet or on the black bar
    Then the sheet goes, and the note's line says "Writing the summary…" while the last of it is written
    Then the note opens with what was said
    And the phone's own model writes its title and summary, when it has one
    And until then, or without it, the note is headed by its first words

  Scenario: Started by mistake?
    Given only a few words were heard when the person pressed stop
    Then the Notetaker asks "Started by mistake?" in the page, over the notes, with Keep and Discard, and no dialog
    And it has room around it, and Discard is in the colour of what cannot be undone
    And Keep keeps the note, Discard moves it to the Trash
    And a new note started instead keeps the short one
    And when nothing at all was heard there is no note, nothing opens, and the Mac's toast says "No speech heard"

  Scenario: The microphone refused
    Given the person refused Puma the microphone
    When they press Start Notetaker
    Then no sheet rises, and the Mac's toast says "Puma can't use the microphone", with Turn on to open Settings
    And it is a toast at the foot of the page, under the record button and over the tabs, never an alert of iOS, and the list scrolls on above it
    And a toast shows on whatever page stands, the Dictation tab, a note or Settings too, so none is missed
    And a toast raised while the recording sheet is up, as the microphone refused, shows above the sheet, in it, and only there
    And while the sheet goes down the toast waits, and comes at the foot of the page once the sheet is gone, never half under it

  Scenario: The microphone goes while a note is recorded
    Then the note stops by itself, the sheet or the bar goes, and what was heard is kept

  Scenario: Back to the notes
    Given a note is open
    When the person presses iOS's own back button
    Then the notes show again

  Scenario: What the keyboard may do
    Given the Puma keyboard has not talked to Puma yet
    Then the notes say "Full Access lets the keyboard talk to Puma. Nothing leaves this phone.", with the same room above and below as the mistake's notice
    And once the keyboard has talked to Puma, which it can only with Full Access, the line goes

  Scenario: Ready for the keyboard
    When Puma has been opened
    Then the Puma keyboard says "Ready until" a time five minutes on, and its mic starts a dictation from any app
    And the microphone goes at that time, or when a note that outlasts it ends
    And while the microphone is off (not allowed, would not open, or taken) the keyboard does not say "Ready until", and its mic opens Puma

  Scenario: The microphone opens without holding the screen
    When Puma opens the microphone, at launch, for the keyboard or for a note
    Then the screen answers at once while the phone's sound system opens it
    And the input is opening until it is on, and Puma says ready only once it is on
    And a sound system that gives no answer within 3 seconds, or says no, leaves the input failed and loses the note that listened, so what was heard still goes in
    And before the microphone is allowed nothing opens, and a note cannot start
    And a headset that comes or goes turns the input off, and opens it again while a note listens

  Scenario: The Puma keyboard keeps its height
    Then the keyboard is as tall ready, recording, after the text, and while Puma is not listening
    And the words over the pill have the pill's two edges

  Scenario: A note's row says where its note stands
    Given the Notetaker's list
    Then a saved note's card shows its name and its time
    And the note being recorded says "Recording" in green, and the one being summed up says "Writing the summary…"
    And the open note is marked, and every card is at least as tall as a finger's target

  Scenario: The calendar card folds
    Given the calendar is not connected
    When I press the round − on its card
    Then the card folds to one slim row with Connect, and stays folded the next time Puma opens
    And once the calendar is connected, the meetings still to come today stand under COMING UP, and a tap starts a note
      with that meeting's name and people
    And when nothing more comes today, the card says "All set for the day"

  Scenario: The black bar keeps the time
    Given the recording sheet is pulled down into the black bar
    When the bar is too narrow for the note's name
    Then the name goes whole and the time stays, never "Ne…"
    And a tap on the bar brings the sheet back, and its round Stop stops

  Scenario: A dictation slides open
    Given the Dictation list on a phone
    When I slide a dictation to the left
    Then Copy and Move to Trash show at its end
    And VoiceOver offers both as the dictation's actions without a slide
