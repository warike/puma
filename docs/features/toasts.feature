Feature: Toasts
  Puma's one kind of alert. One card: a sign only for success, warning and danger, a title, at most one quiet line,
  at most one button, and a cross, the buttons on the middle of the card. Puma says less: nothing the pill, a button
  or the page already shows.

  Scenario: In Puma's window
    Given a window of Puma is the one the person types in
    When Puma has something to say
    Then a toast stands in the bottom right corner of that window, over a sheet too
    And none stands beside the pill, nor in the window behind

  Scenario: Above the bar to ask anything
    Given the page has the bar to ask anything, as Notetaker and a note have
    When a toast comes
    Then it stands above the bar, as far from it as from the edge of the window, and covers none of its buttons
    And above an answer that stands over the bar
    And a sheet with buttons at its foot, as Shortcuts and the naming of speakers, makes room for it above them
    And on no page does a toast cover a button that takes a click, in the largest window and the smallest
    And where the page has no free corner for it, what the page shows moves up above it while it stands

  Scenario: With another app in front
    Given the person types in another app
    When Puma has something to say
    Then the newest toast stands alone where "Meeting detected" appears: under the notch, or in the place of the pill
    But while Puma records, the pill stays, and the toast stands beside it or under the notch with it
    And it never takes the keyboard from the app the person types in
    And an offer or a question stands over it until it is answered or gone

  Scenario: How long
    When a toast comes
    Then it goes after 4.5 seconds
    And while the pointer is on it the time stands still, and runs on when the pointer leaves
    But a toast that asks the person to act, with Turn on or Try again, stays until they press it or the cross
    And it goes by itself once what it asked is done: pasting allowed, the microphone working, the notetaker stopped
    And past three the oldest goes, but one that asks the person to act goes last

  Scenario: A stack
    When a second and a third toast come
    Then the newest stands in front and the others peek out behind it, at most three
    And a toast with the same title as one on show takes its place

  Scenario: What Puma says
    Then it says, with its tone:
      | tone    | title                          | line                                  | button    |
      | warning | The microphone went away       | What was said is saved.               |           |
      | plain   | No speech heard                | Nothing was saved.                    |           |
      | warning | Puma can't hear your Mac       | Turn on your Mac's sound for calls.   | Turn on   |
      | danger  | The speech model didn't load   | Nothing was recorded.                 | Try again |
      | danger  | The microphone didn't start    | Nothing was recorded.                 |           |
      | danger  | Puma can't hear the call       | The room is still written down.       |           |
      | plain   | Still getting ready            | Try again in a moment.                |           |
      | success | Microphone on                  | Press the key again to talk.          |           |
      | warning | Puma can't use the microphone  | Turn it on to dictate and take notes. | Turn on   |
      | warning | Puma can't paste yet           | Your words are on the clipboard.      | Turn on   |
      | plain   | No dictation yet               |                                       |           |
      | success | Copied                         |                                       |           |
      | success | Shortcut saved                 |                                       |           |
      | success | Copied. Paste to add it        |                                       |           |
    And the last one only on the iPhone, when its keyboard was not there to take the text
    And never the words of an error of macOS
    And Turn on opens System Settings only when it is pressed

  Scenario: What Puma does not say
    Given the notetaker or a dictation runs
    Then pressing to start another says nothing: the pill shows what runs
    And Move to Trash is greyed out for the note being recorded

  Scenario: VoiceOver
    When a toast comes
    Then VoiceOver reads its title and its line
    And it reads it once: not again when the phone's other tab, or a sheet that rises, shows it anew

  Scenario: Large text on the phone
    Given the phone's text is at one of its largest sizes
    When a toast comes
    Then its title and its line show every word, not cut at two lines
    And on the Mac a toast keeps its one width and its two lines
