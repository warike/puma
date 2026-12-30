Feature: The main window
  Scenario: Find a note
    Then dictations are on Home and meetings are on Notetaker, by day

  Scenario: Search
    When the person opens the search and closes it with its cross or Escape
    Then every meeting is listed again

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

  Scenario: Delete a note
    When the person deletes a note
    Then its file is in the Trash

  Scenario: Settings
    Then the person can choose the microphone, languages, theme, live text and who writes summaries
    And there is always at least one language
