import Foundation
import PumaCore

/// An hour of a meeting that never happened: three people, about 10,000 words, with lines to look for at the start, in the
/// middle and at the end. Every name and place in it is made up.
public enum InventedMeeting {
    public static let speakers = ["Ines Varga", "Tomas Reyes", "Priya Lund"]
    public static let first = "Welcome everyone, today we settle the lighthouse budget before the winter."
    public static let middle = "Halfway through, the orchard survey says the north field needs new pipes."
    public static let last = "To close: the ferry timetable goes out on Friday, and Tomas sends it."
    public static let thoughts = "Ask Priya whether the pipes fit the budget"
    /// What a summary of the whole of it names: one subject from each part.
    public static let subjects = ["lighthouse", "orchard", "ferry"]

    private static let filler = [
        "We went through the numbers from the last quarter and most of them held up",
        "The team on the coast asked for one more week to finish the drawings",
        "Nobody wants to spend the reserve before the storms have been counted",
        "The volunteers can paint on weekends if somebody brings the ladders",
        "Let us keep the old supplier until the new one shows a sample",
    ]

    /// A notetaker note, as one ends up after the voices were told apart.
    public static func note(date: Date = Date(timeIntervalSinceReferenceDate: 820_000_000)) -> Note {
        var note = Note(kind: .notetaker, date: date)
        note.title = "Harbour committee"
        note.seconds = 3_600
        note.guests = speakers
        note.thoughts = thoughts
        note.names = ["You": speakers[0], "Speaker 1": speakers[1], "Speaker 2": speakers[2]]
        note.write(turns())
        return note
    }

    static func turns() -> [Turn] {
        let who = ["You", "Speaker 1", "Speaker 2"], count = 600
        return (0..<count).map { index in
            let said = switch index {
            case 0: first
            case count / 2: middle
            case count - 1: last
            default: "\(filler[index % filler.count]), as point \(index) of the hour."
            }
            return Turn(who: who[index % who.count], sentences: [said])
        }
    }
}
