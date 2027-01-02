Feature: A note and the search on the iPhone and the iPad
  The Mac's note, in the phone's room: the same heading, pages, summary and menu. The search is the Mac's own (ADR 0002),
  and nothing leaves the phone for it.

  Scenario: A note's three pages
    Given a note is open
    Then it is headed by the Mac's title, which can be edited there, or by its first words until it has one
    And a long title takes two lines on the phone's page before it is cut
    And under it the day, the time and how long, as "Yesterday • 16:40 • 24 min"
    And the system's segmented control shows My thoughts, Transcript and Summary, one at a time
    And My thoughts is room to write, Transcript is who said what, and Summary is the Mac's: being written, written, or why it is not
    And Write the summary shows only when it can be pressed; in its place one quiet line says why not:
      | Why                              | The line                                                                                 |
      | no Apple Intelligence            | Nothing on this phone can write a summary: it needs Apple Intelligence.                  |
      | Apple Intelligence turned off    | Needs Apple Intelligence, which is off. Turn it on in Settings, Apple Intelligence & Siri. |
      | fewer than 20 words              | Only a few words were captured: too few for a summary.                                   |

  Scenario: What a note can do
    When I press the three dots on a note
    Then Copy transcript, Copy summary, Share and Move to Trash show, as on the Mac, each grey where it cannot be done
    And Move to Trash takes the note away and goes back to the notes

  Scenario: The search before words are typed
    When I press Search in the Notetaker's header on the iPhone
    Then a sheet named Search rises with the system's field, "Titles and words"
    And Puma's mark on a round tile says "Find your notes" and "Search the titles and every word that was said."
    And the cross closes the sheet, and so does a swipe down

  Scenario: The notes found
    When I type "pricing"
    Then the notes that have the word show, the best match first, under "3 results"
    And each says its day and the words around where the word was said, as "Yesterday • “…then pricing, if there is time…”"
    And a note the words do not find is not there, and words with nothing found say "Nothing with “pricing”"
    And a note pressed there opens, and the sheet goes
    And it finds notes only: a dictation with the word is in the Dictation tab, not here

  Scenario: The search keeps up with typing
    Given many notes
    When I type a letter more before the last search has ended
    Then the search for the older words stops between two notes, and what it found is dropped
    And the last results stay until the new ones come
    And the screen does not wait for the search, which reads the notes away from the main thread

  Scenario: The search on the iPad
    Given the iPad's screen is wide
    Then the search is the field of the list itself, as the iPad's own lists have it
    And what it finds takes the list's place, and a note pressed there opens while the search stays for the way back

  Scenario: One sheet at a time
    Given a note is recorded and its sheet is pulled down into the black bar
    When I open the search and press a note it found
    Then the search's sheet gives way to the recording's sheet, which comes back
    And two sheets never stand over the page at once
