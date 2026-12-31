Feature: Insights
  Scenario: What the notes add up to
    When the person opens Insights in the sidebar, under Notetaker
    Then every number is worked out from the notes on this Mac when the page opens, and nothing new is stored
    And the page compares the person only with themselves, and with typing: no one else, and no leaderboard

  Scenario: Streak
    Then the streak is the days in a row with a dictation or a meeting, up to today; a day that has only just begun does not break it
    And under it is the longest streak there ever was
    And the last 15 weeks stand as squares, a week a column, ending today with a ring around it
    And a day with no note is blank, one note is light green, two or three a deeper green, four or more the darkest

  Scenario: Words, Notetaker and speed
    Then Words dictated counts the words of every dictation, and says what it is about as long as: a letter, a short story, a novella, a short novel, a novel
    And Notetaker counts its time in hours, or in minutes under an hour, and how many meetings it took notes of
    And Dictation speed is the words a minute of the dictations that know how long they took, on a half ring, beside typing's usual 40
    And Home's numbers are the same count: every word, every note and the streak

  Scenario: Nothing yet
    Given there are no notes
    Then every card says plainly that there is nothing yet, and how to start
    And without a dictation that knows its length, the speed card says the speed is not known yet

  Scenario: Opening Insights
    When the page opens
    Then its numbers count up once and the half ring fills with them, and after that nothing moves
    And for someone who asked macOS to reduce motion they stand at once
