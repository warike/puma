Feature: Connect Claude or ChatGPT
  Puma signs in only through the providers' own command lines on this Mac, and keeps no key.

  Scenario: Connect Claude
    Given Claude Code is on this Mac and not signed in
    When the person presses Connect on Claude's card
    Then Claude Code's own sign-in opens claude.ai
    And when Claude's page shows a code and the person copies it and comes back, Puma hands it to Claude Code and keeps nothing
    And Claude is connected and writes the summaries and answers

  Scenario: Connect ChatGPT
    Given Codex is on this Mac
    When the person presses Connect on ChatGPT's card
    Then the card shows Codex's code, which works for 15 minutes, and opens auth.openai.com/codex/device
    And when the person enters it there, Puma sees the sign-in finish by itself
    And ChatGPT, through Codex on this Mac, writes the summaries and answers

  Scenario: Already signed in
    Given the command line is signed in already
    When the person presses Connect
    Then it is connected at once

  Scenario: What can go wrong
    Then a missing command line offers Get, which opens its official page
    And no network says Puma could not reach the company, with Try again
    And a wrong code asks for it again
    And a sign-in that waits too long, or a code that expires, stops and offers to start again
    And a code pasted after the end is not sent
    And a provider that was connected and whose command line signed out says so, and Connect signs in again
    And choosing a signed-out provider signs in again; it does not become a writer that cannot write
    And Cancel stops it at every step
    And a sign-in that waits for its code holds up nothing else: the other card, and every summary and answer, still hear their command line

  Scenario: Enabled means it writes
    When Claude or ChatGPT is connected, or This Mac is chosen
    Then that one writes the next summary by itself
    And a note that waited for a choice gets its summary at once
    And a question goes to the same writer
    And a summary, an answer or a look at the sign-in never waits for the Mac to have a thread free: it is given its words and stopped on time even while the app is busy

  Scenario: Disconnect, Off, or not chosen
    When the person disconnects, chooses Off, or chooses another writer
    Then nothing more is sent to that provider
    And nobody is signed out of their own command line

  Scenario: Every writer reads the whole meeting
    Given an hour of meeting with three speakers
    Then each writer gets the same instructions and the whole transcript, the names and the person's own notes
    And This Mac reads every piece of what was said, a few pages at a time, and keeps the meeting, the names and the notes whole

  Scenario: Apple's model reads a long meeting within its window
    Given a meeting of 34 minutes or of two hours, in any language, with or without punctuation
    When This Mac, or the phone's own model, writes its summary
    Then every answer of the model is bounded, so a note that rambles cannot fill the window
    And a summary stopped by its bound ends on its last whole line
    And a piece the model finds too big is cut in two and both halves are read, in order, none left out
    And when the last call is too big, what was said is boiled down once more and the summary is written
    And it always ends: no piece is cut below 500 characters, and what still does not fit is said in Puma's words

  Scenario: The model's troubles in Puma's words
    When Apple's model fails: off, still getting ready, a device it does not run on, too long, a language it does not write, a refusal, busy, or stopped
    Then the summary or the answer says one of Puma's own sentences with what to do next, never Apple's text
    And on the Mac it adds "Or choose Claude or ChatGPT in Settings, Agents." where that helps, and points to System Settings
    And on the phone it points to Settings, Apple Intelligence & Siri, and offers no other writer
    And a summary that takes too long names "This Mac" on the Mac and "Apple's model" on the phone
