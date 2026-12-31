# ADR 0002: Search many meetings on the Mac, never boil them down

Status: Accepted. Scenarios in `docs/features/library.feature` (Ask about all meetings). Changes point 6 of ADR 0001 for questions about all meetings.

## Context

People ask about many meetings at once: "what did I promise…", "how many calls with…". A model reads at most 150,000 letters. Until now `Material.allMeetings` sent the newest meetings' summaries until that limit and said how many it left out, so an old meeting, or a detail said only in a transcript, could not be found, and a question that counts got a wrong number.

The owner compared three ways on 300 invented meetings, with 25 questions, the same prompt and the same model:

| Way | Right of 25 | Cost |
|---|---|---|
| The newest summaries until the limit (as it was) | 7.7 | 149,000 letters |
| Old meetings boiled down by the model (compaction) | 17 | 8 more calls to the model; a detail only in a transcript is gone |
| A word search on the Mac | 25 | 40,000 letters |

Compaction loses what a summary of a summary does not keep, costs calls before every answer, and has to be made again as meetings come in. The search loses nothing that was said, costs nothing outside the Mac, and sends less.

## Decision

1. **No compaction. A search on the Mac chooses what is sent.** When every meeting fits, all of them go, as before. When they do not, the material is a line with the title and date of every meeting, so a counting question can count, and the 15 meetings that best match the question, each with its summary (or the start of its words) and its 2 best transcript passages, each with the neighbour that scores higher.
2. **BM25 over the title, guests, summary and transcript.** A word counts by its first 5 letters, without case or accents, so "invoices" finds "invoicing" and "Résumé" finds "resume". Words match by Lucene's rarity, so "the" weighs almost nothing; a passage needs at least 40% of the best passage's score, so a second passage is not picked for "the" alone. Meetings that score the same keep their order, so a question that matches nothing gets the newest.
3. **One pure type.** `MeetingSearch` in `PumaCore/Writing` imports Foundation only. It is made for one question and kept nowhere: no index on disk, no store, no task. `Material.allMeetings(_:question:closeness:)` takes the question; `TalkModel` hands it over.
4. **Off the main thread.** On 1,000 meetings (4.6 million words) the search and the material take 131 to 135 ms (median of 15 runs each of 3 questions, 129 to 149 ms in all) on an M2 Pro, more than the 50 ms budget, and even a loop that only counts the bytes takes 48 ms. So `MeetingsMaterial`, a model in `PumaUI/App/Models`, makes it in a `@concurrent` function, and `TalkModel` waits for it inside the task that asks the writer. PumaCore starts nothing.
5. **Meaning for a question in another language.** A question in Spanish or Dutch about English meetings shares few words with them. `MeaningService` in `PumaCore/Ports` says how near each meeting in another language than the question is, by meaning; its adapter `MacMeaning` in `PumaAdapters/Meaning` uses Apple's `NLContextualEmbedding` (one model for the languages of a script, the mean of its token vectors) on the meeting's title and the start of its summary; `ScriptedMeaning` in `PumaMocks` stands in for it. When it says anything, the last 5 of the 15 places go to the nearest meetings the words did not choose. It is asked only when not everything fits, skips meetings in the question's own language, and keeps its vectors in memory until the app quits: no store. Without the model's files on the Mac it says nothing, and words alone choose.
6. **A new row in the import table**: `PumaAdapters/Meaning/` may import Foundation, PumaCore and NaturalLanguage, in `tools/native/lint-arch.mjs` and `docs/native-conventions.md`.

## Why meaning stays

Measured on 300 invented meetings: 30 about one thing each, 270 everyday ones about other things, each of the 30 asked for in Spanish, Dutch and English with no name in common (`MeaningBench` in PumaAdaptersTests). How often the meeting asked for is among the 15 sent:

| Question | Words alone | Words, and 5 places by meaning |
|---|---|---|
| Spanish | 10 of 30 | 25 of 30 |
| Dutch | 10 of 30 | 25 of 30 |
| English | 30 of 30 | 30 of 30: meaning skips meetings in the question's language |

Apple's `NLEmbedding.sentenceEmbedding` is one model per language and has none for Dutch; asked across languages it put the right meeting first 3 to 10 times in 100, worse than words. Mixing both lists by reciprocal rank fell to 14 or 15 of 30, because a list of words that match nothing is only the newest meetings.

## Consequences

- A question about a big library sends about half the letters it did, and finds what is only in a transcript.
- The first question in another language than the meetings reads every meeting's gist once, about 13 ms each on an M2 Pro: some 13 seconds for 1,000. Later questions use what it kept.
- macOS may fetch the model's files the first time it is asked for them; no meeting leaves the Mac for that.
- A meeting in a script with another model (Japanese for a question in Latin letters) gets no closeness and is found by words only.

## Gates

| Gate | Checked by |
|---|---|
| A detail only in a transcript is found; a counting question gets every title line; what fits goes whole | `MeetingSearchTests` in PumaCoreTests |
| The rare word ranks first; a passage comes with its neighbour; word starts match inflected forms; no match gets the newest | `MeetingSearchTests` |
| Meaning takes the last five places, never the first ten | `MeetingSearchTests.meaningTakesTheLastFivePlaces`, `ModelTests.aLibraryTooBigToSendIsSearchedWithMeaning` |
| A Spanish question lands on the English meeting; nothing without a language | `MacMeaningTests` in PumaAdaptersTests |
| Under a loose budget always; 1,000 meetings measured | `MeetingSearchTests.theSearchStaysQuick`; `PUMA_SEARCH_BENCH=9 swift test -c release --filter MeetingSearchBench` |
| Cross-language recall, words against words and meaning | `PUMA_MEANING_BENCH=1 swift test --filter MeaningBench` |

## Revisions

- 2026-12-31, Accepted: search on the Mac instead of compaction, after the owner's comparison; meaning kept for questions in another language, after `MeaningBench`.
