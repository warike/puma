Feature: After the call
  Scenario: Voices are told apart
    Given two people spoke on the call
    Then the note shows You, Speaker 1 and Speaker 2
    And telling them apart adds about 100 MB to what Puma uses, not 500

  Scenario: Give the speakers names
    Given the meeting is in the calendar
    When the person opens Assign speakers
    Then the guests are suggested
    And the chosen names go into the transcript and the summary

  Scenario: Nobody reads the note before a choice
    Given no writer was chosen
    Then the note asks to choose Claude, ChatGPT or This Mac
    And each choice says what is sent before it is made
    And no word has left the Mac
    And a summary written before does not offer to be written again

  Scenario: What a provider gets
    Given Claude or ChatGPT was chosen
    Then each new meeting is summarised when it ends
    And its words, title, guests and typed notes go to Anthropic through Claude Code, or to OpenAI through Codex
    And a question about all meetings sends what Ask about all meetings says, and nothing more

  Scenario: A summary that cannot be written
    When the writer is signed out, has no network, stops halfway, writes nothing, or takes more than ten minutes
    Then the writer is stopped, the note says why, and offers to write it again
    And the note itself is kept

  Scenario: Ask about the meeting
    Given a writer was chosen
    When the person asks a question below the note
    Then the answer comes from that meeting

  Scenario: Copy and search
    Then the whole transcript can be copied
    And a search marks where the words were said
