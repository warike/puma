Feature: The main window
  Scenario: Find a note
    Then dictations are on Home and meetings are on Notetaker, by day

  Scenario: Open a meeting from the list
    When the person clicks a meeting, or presses its name with an app that reads the screen
    Then the meeting opens

  Scenario: Every button does what its name says
    When the person presses any button in any window
    Then what its name says changes: the page, a panel, a note, the clipboard, a setting, or what macOS or a sign-in is asked
    And a button that is turned off, or chooses what is chosen already, changes nothing

  Scenario: Search
    When the person opens the search and closes it with its cross or Escape
    Then every meeting is listed again

  Scenario: A narrow window
    Given the window is as narrow as Puma lets it be
    Then a button of a page's header keeps its words: the page's title is cut first
    And Search, short of room, shows only its magnifying glass, and names itself under the pointer
    And an open search gets narrower, down to a least width

  Scenario: Ask about all meetings
    Given a writer was chosen
    When the person asks a question on Notetaker
    Then the writer gets every meeting with its summary, or the start of its words, when they all fit
    And a meeting with too little to read for a summary is left out; with none left, the arrow stays grey and nothing is sent
    And when they do not, a line with the title and date of every meeting, so it can count them
    And the 15 meetings that best match the words of the question, each with its summary and its two best passages, each passage with the one next to it
    And a word counts by its first five letters, without case or accents, so "invoices" finds "invoicing"
    And a detail said only in a transcript is found
    And when the question is in another language than a meeting, five of the 15 are the nearest in meaning, found on this Mac
    And the search never holds up the window

  Scenario: In the Dock
    Given Puma runs
    Then its icon is in the Dock
    When the person clicks it
    Then the window they were in comes to the front, or Home and Notetaker when none is open
    And hiding Puma leaves the pill where it is

  Scenario: Connect the calendar
    Given no calendar is connected
    Then Notetaker and Settings offer to connect one
    And after the person answers macOS's question, yes or no, the window they were in comes back to the front
    And after that the next meeting is shown with its time

  Scenario: What else can be done with a note
    When the person opens the ••• of a note, in the list or in its window
    Then it is the menu of macOS, and every line has its sign: the same sign wherever it stands
    And Move to Trash stands last, below a line, in red

  Scenario: Delete a note
    When the person deletes a note
    Then its file is in the Trash

  Scenario: Settings
    Then the person can choose the microphone, languages, theme and live text
    And Agents has a card for Claude, ChatGPT and This Mac, where the writer is chosen
    And every card is equally high, also while the person signs in
    And where a writer stands is a sign beside its name, whose words come up under the pointer; words show only when the person has something to do
    And the page says once what of a meeting Claude and ChatGPT get
    And there is always at least one language, and the chosen ones are said once, in their dropdown
    And every dropdown and field is equally wide, and the name of every page stands on one line
    And the window opens tall enough that every page of Settings shows whole, with nothing to scroll
    And a page that does not fit makes the window taller until it shows whole
    And on a screen too small for that the window fits the screen, and Settings scrolls
    And Settings scrolls too when the person drags the window smaller while it shows

  Scenario: A choice in Settings
    When the person presses the microphone, the languages, the controls, the theme, or who writes summaries
    Then it is Puma's own dropdown: it says the choice and has arrows, and a long name is cut, whole under the pointer
    And its list comes up on a card of its own above the page, the chosen line ticked, so nothing later on the page covers it and no sheet cuts it
    And in dark the card is a step lighter than the page, with an edge that shows
    And it opens upward where there is no room below, and a long list scrolls within itself
    And a pick closes it; a language is ticked, or loses its tick, and the list stays open
    And a click anywhere else closes it, and so does Escape, and nothing is chosen
    And with the keyboard Space or Return opens it, the arrows go from line to line, Return picks, and the keys go back to the dropdown
    And VoiceOver reads it as a button with its choice, the chosen lines as selected, and while it is open only the list and a button that closes it

  Scenario: Opening Settings
    When the person opens Settings, or the sheet to name the voices of a note
    Then the window dims and the sheet rises into place with a small swing
    And closing it is at once

  Scenario: Changing page
    When the person goes between Home, Notetaker and Insights, between the pages of Settings, or between the tabs of a note
    Then the highlight slides to the chosen row or tab
    And the page comes in out of a short blur, the way the notch's cards do
    And answers, tips, the jump to the bottom and the list of names come in the same way and go at once

  Scenario: Less motion
    Given the person asked macOS to reduce motion
    Then every sheet, page, card and highlight only fades or jumps to its place

  Scenario: The light and dark button
    Then it stands in the corner of the title bar as far in as the window's own three buttons, on their line
    And its light stays at least 8 points from the window's round corner
    And every icon in the window keeps 8 points from the edge of the card, sheet or button it sits in
