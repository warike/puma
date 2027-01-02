Feature: The Puma keyboard on the iPhone and the iPad
  The keyboard asks and the app listens: the sound stays in the app, and the keyboard only puts in the text it asked for.

  Scenario: One globe and one mic
    Then the keyboard shows its own globe only where iOS draws none under it
    And it tells iOS it has its own dictation key

  Scenario: The mic starts a dictation
    Given Puma is ready
    When the person taps the round mic
    Then the letters give way to one calm surface: a round cross, a tick where the mic was, white bars and "Listening…"
    And the live words take its place, at most three lines, with the name of the microphone Puma hears with

  Scenario: A second tap starts nothing
    Given a dictation is open
    When the person taps the mic again
    Then the same dictation goes on

  Scenario: The tick puts the text in the field, once
    Given Puma said it listens
    When the person taps the tick
    Then the text is in the field and kept as a note
    And asking again puts nothing more in
    And the mic is back at once, ready until the time Puma last said, or, past it, a tap opens Puma
    And before Puma says it listens the tick is off, for VoiceOver too, the cross still throws the ask away, and the dictation still begins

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
    Then Puma asks for the microphone, and while it opens it the keyboard says "Getting ready…"
    And once it is on, the keyboard's mic starts a dictation
    And when the microphone is refused or does not open, the keyboard stops saying "Getting ready…" and its mic opens Puma
    And Puma stays ready for the time chosen in Settings, as after the Dictation page's round button

  Scenario: Another link only wakes Puma
    When Puma is opened by any link but the keyboard's own
    Then Puma comes to the front, asks for nothing and makes nothing ready

  Scenario: No answer to a tap
    Given Puma looked ready
    When a tap gets no answer within a second
    Then the keyboard takes its ask back and Puma opens, starting no dictation of it

  Scenario: The notetaker has the microphone
    Given the notetaker is running
    When the person taps the mic
    Then the keyboard says "Puma is taking notes" beside its mic and starts nothing

  Scenario: Text is never lost
    Given the keyboard that asked is gone, or does not say it put the text in within a second
    Then the text is on the clipboard and Puma says "Copied. Paste to add it"

  Scenario: The letters are the system's
    Given the keyboard shows its letters
    Then a letter is a capital where the field asks for one, at the start of a sentence or of each word, or always
    And shift tapped twice locks the capitals, and shift again lets them go
    And shift, 123 and #+= show the other keys, and ABC or a space after figures brings back the letters
    And a press counts for the nearest key, between two keys and beside the edge keys too

  Scenario: Typing as on the system's keyboard
    Given the keyboard shows its keys
    Then two spaces after a word make a full stop and a space
    And a held delete repeats, and after a while takes a word at a time
    And a held letter offers its accents in Spanish, Dutch, German and French, and lifting on one types it
    And on an iPhone the letter shows larger over the key while the finger is on it, and the keys click as the person set
    And any other key, and every key on an iPad, takes the other key's fill while the finger is on it, as the system's do
    And a held space moves the cursor as the finger slides
    And a finger that lands while another is still down counts the other's key, so two thumbs typing fast lose none
    And each such key types as the keys are when it counts: H then I at the start of a sentence is "Hi"
    And a touch iOS takes away, or keys that go away under the finger, type nothing more: a held delete stops
    And VoiceOver offers a letter's accents as actions of its key
    And nothing typed is corrected, kept or sent anywhere

  Scenario: The keys the field asks for
    Given a field that asks for an e-mail address, a web address, a search, a number or a figure
    Then the keys beside the space are what it needs: @ and a full stop, a full stop, a slash and .com, or a full stop
    And a field for a number shows a pad of digits, with a decimal point where it wants one
    And where iOS draws no globe, the pad has one at its bottom left
    And the return key shows the field's word, as "go", "search", "send" or "done"

  Scenario: The keyboard shown again is the only one
    Given the keyboard went away and came back, as often as the person likes
    Then only the keyboard on the screen is kept: the one that went takes its keys and their models with it
    And a start from its mic starts one dictation, which one speech reader hears, however often each side beats

  Scenario: One keyboard for every language
    Then the keyboard is listed under every language, as "mul" in its settings
    And it has Apple's keyboard height upright, on its side and on an iPad

  Scenario: The mark opens Puma
    When the person taps Puma's mark on the left of the keyboard's bar
    Then Puma opens on its notes, where its languages and microphone are, closing a note that was open, and asks for nothing

  Scenario: Nothing moves while Puma listens
    When the person taps the round mic
    Then the bars and the live words take the letters' place, on the same grey glass and at the same height
    And the words show at most their newest three lines, in larger type

  Scenario: A narrow black bar keeps the time
    Given the black bar shows the time and the words after it
    When the bar is too narrow for both
    Then the words go whole and the time stays, never a word cut short
