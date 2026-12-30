Feature: After the call
  Scenario: Voices are told apart
    Given two people spoke on the call
    Then the note shows You, Speaker 1 and Speaker 2

  Scenario: Give the speakers names
    Given the meeting is in the calendar
    When the person opens Assign speakers
    Then the guests are suggested
    And the chosen names go into the transcript and the summary

  Scenario: Nobody reads the note before a choice
    Given no writer was chosen
    Then the note asks to choose Claude or This Mac
    And no word has left the Mac

  Scenario: What Claude gets
    Given Claude was chosen
    Then each new meeting is summarised when it ends
    And its words, title, guests and typed notes go to Anthropic
    And a question about all meetings sends their summaries, or the start of their words

  Scenario: Ask about the meeting
    Given a writer was chosen
    When the person asks a question below the note
    Then the answer comes from that meeting

  Scenario: Copy and search
    Then the whole transcript can be copied
    And a search marks where the words were said
