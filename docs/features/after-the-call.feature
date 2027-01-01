Feature: After the call
  Scenario: Voices are told apart
    Given two people spoke on the call
    Then the note shows You, Speaker 1 and Speaker 2
    And telling them apart adds about 100 MB to what Puma uses, not 500

  Scenario: The note does not wait for its speakers
    Given a call has ended
    Then the note shows You and Them at once
    And the speakers come in when they are told apart
    And the voices were told apart while it recorded, ten seconds at a time, so at the end they are only joined
    And a resumed meeting is told apart over both parts, by joining what was heard of the voices in each
    And no sound is kept for it after the call: only the words, and what was heard of the voices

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

  Scenario: The suggestion in the ask bar
    Then the bar offers one suggestion in a few whole words, never cut off: the hint gives way
    And while the meeting records it offers "What did I miss?"
    And a meeting with other people in it, invited or heard, offers "Follow-up email", which asks for a follow-up email
    And a note where only the person speaks offers "Sum up my points"
    And Notetaker offers "What did I promise?" about all meetings
    And under the pointer the bar lifts a little and the suggestion lights; clicked into, it shows a ring
    And typing swaps the suggestion for the send button
    And with Reduce Motion the bar changes at once

  Scenario: Copy and search
    Then the whole transcript can be copied
    And a search marks where the words were said
