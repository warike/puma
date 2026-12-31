import Foundation
@testable import PumaAdapters
import PumaCore
import Testing

/// Does meaning find what words miss? 300 invented meetings in English: 30 about one thing each, 270 everyday ones about
/// other things; each of the 30 asked for in Spanish, Dutch and English, sharing no name with it. It counts how often the
/// meeting asked for is among the 15 sent, by words alone and by words with meaning. Off unless `PUMA_MEANING_BENCH` is
/// set: `PUMA_MEANING_BENCH=1 swift test --filter MeaningBench`.
private let isOn = ProcessInfo.processInfo.environment["PUMA_MEANING_BENCH"] != nil

@Suite struct MeaningBench {
    @Test(.enabled(if: isOn)) func crossLanguageRecall() async {
        let notes = Self.library(), meaning = MacMeaning(), gists = Material.gists(notes), targets = notes.suffix(Self.cases.count)
        print("BENCH meetings \(notes.count) asked \(targets.count)")
        for (name, questions) in [("es", Self.cases.map(\.spanish)), ("nl", Self.cases.map(\.dutch)), ("en", Self.english)] {
            var words = 0, both = 0
            let clock = ContinuousClock(), began = clock.now
            for (question, target) in zip(questions, targets) {
                let search = MeetingSearch(question), close = await meaning.closeness(of: question, to: gists)
                if search.best(notes, count: 15).contains(where: { $0.id == target.id }) { words += 1 }
                if search.best(notes, count: 15, closeness: close).contains(where: { $0.id == target.id }) { both += 1 }
            }
            print("BENCH \(name) in the 15 sent: words \(words)/\(targets.count), words and meaning \(both)/\(targets.count), \(clock.now - began)")
        }
    }

    /// The everyday meetings first and newest, so that a question matching nothing does not land on the 30 by their order.
    static func library() -> [Note] {
        let subjects = ["budget", "roadmap", "supplier", "warehouse", "newsletter", "survey", "invoice", "training", "printer", "contract",
                        "schedule", "audit", "podcast", "brochure", "parking", "canteen", "logo", "inventory", "volunteers", "translation"]
        let verbs = ["reviewed", "postponed", "approved", "questioned", "split", "rewrote", "priced", "moved", "cancelled", "checked"]
        var seed: UInt64 = 3
        func pick<T>(_ from: [T]) -> T {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return from[Int((seed >> 33) % UInt64(from.count))]
        }
        let everyday = (0..<270).map { _ in
            let one = pick(subjects), two = pick(subjects), three = pick(subjects)
            return (title: "\(one.capitalized) sync", said: "We \(pick(verbs)) the \(one) and the \(two); \(pick(["Mira", "the team", "finance", "the board"])) \(pick(verbs)) the \(three) for next quarter.")
        }
        return (everyday + cases.map { (title: $0.title, said: $0.said) }).enumerated().map { index, meeting in
            var note = Note(kind: .notetaker, date: Date(timeIntervalSinceReferenceDate: 820_000_000 - Double(index) * 86_400))
            note.title = meeting.title
            note.summary = meeting.said
            return note
        }
    }

    private static let cases: [(title: String, said: String, spanish: String, dutch: String)] = [
     ("Van hire", "We rented a moving van for the office move; it costs too much, so we look for a cheaper truck next week.", "¿Cuánto cuesta alquilar la furgoneta para la mudanza?", "Wat kost het huren van de verhuisbus?"),
     ("Roof leak", "Water drips through the roof above the kitchen after every storm; the builder comes on Monday to fix the tiles.", "¿Cuándo viene el albañil a arreglar el techo que gotea?", "Wanneer komt de aannemer het lekkende dak repareren?"),
     ("Hiring a nurse", "The clinic needs a night nurse; we interview two candidates and choose one by Friday.", "¿A quién contratamos como enfermera de noche?", "Wie nemen we aan als nachtverpleegkundige?"),
     ("Dog adoption", "The shelter has a puppy for us; we must buy a leash, a bed and food before we bring the dog home.", "¿Qué hay que comprar antes de adoptar el perro?", "Wat moeten we kopen voordat we de hond adopteren?"),
     ("Wedding cake", "The bakery proposes a lemon cake with three layers for the wedding, delivered on Saturday morning.", "¿De qué sabor será la tarta de la boda?", "Welke smaak krijgt de bruidstaart?"),
     ("Tax return", "The accountant needs the receipts for the tax return before the end of April, or we pay a fine.", "¿Cuándo hay que entregar los recibos para la declaración de impuestos?", "Wanneer moeten de bonnetjes voor de belastingaangifte binnen zijn?"),
     ("Garden fence", "The neighbours want to share the cost of a new wooden fence between the gardens.", "¿Quién paga la nueva valla de madera del jardín?", "Wie betaalt het nieuwe houten hek in de tuin?"),
     ("School trip", "The children go to the museum by train; parents must sign the permission form by Thursday.", "¿Cuándo deben los padres firmar el permiso para la excursión?", "Wanneer moeten de ouders het toestemmingsformulier voor het schoolreisje tekenen?"),
     ("Broken laptop", "The screen of my laptop cracked; the repair shop replaces it for two hundred, or I buy a new computer.", "¿Cuánto cuesta reparar la pantalla del portátil?", "Wat kost het om het scherm van de laptop te maken?"),
     ("Flu vaccine", "The doctor offers the flu vaccine to everyone over sixty in October at the health centre.", "¿Cuándo se pone la vacuna de la gripe?", "Wanneer krijgen we de griepprik?"),
     ("Car insurance", "The car insurance goes up next year; we compare three offers and switch if one is cheaper.", "¿Vamos a cambiar el seguro del coche?", "Stappen we over naar een andere autoverzekering?"),
     ("Choir concert", "The choir sings in the church at Christmas; we need more tenors and a pianist.", "¿Qué voces faltan para el concierto del coro en Navidad?", "Welke stemmen ontbreken er voor het kerstconcert van het koor?"),
     ("Bike lane", "The city plans a bicycle lane on the main street, which removes forty parking places.", "¿Cuántas plazas de aparcamiento se pierden por el carril bici?", "Hoeveel parkeerplaatsen verdwijnen door het fietspad?"),
     ("Kitchen remodel", "We choose white cabinets and a stone counter; the old oven stays, the fridge is replaced.", "¿Qué electrodoméstico se cambia en la reforma de la cocina?", "Welk apparaat wordt vervangen bij de verbouwing van de keuken?"),
     ("Lost passport", "My passport was stolen at the station; the embassy gives an emergency document in three days.", "¿Qué hago con el pasaporte robado?", "Wat moet ik doen met mijn gestolen paspoort?"),
     ("Swimming lessons", "Our daughter starts swimming lessons on Wednesday afternoons at the public pool.", "¿Qué día son las clases de natación de mi hija?", "Op welke dag heeft mijn dochter zwemles?"),
     ("Electricity bill", "The electricity bill doubled this winter; we install solar panels on the roof in spring.", "¿Por qué subió tanto la factura de la luz?", "Waarom is de stroomrekening zo gestegen?"),
     ("Book club", "The book club reads a long novel about a sailor; the next meeting is at my house.", "¿Dónde es la próxima reunión del club de lectura?", "Waar is de volgende bijeenkomst van de leesclub?"),
     ("Moving abroad", "We consider moving to another country for work; the children would need a new school and we must learn the language.", "¿Qué pasa con los niños si nos mudamos al extranjero?", "Wat gebeurt er met de kinderen als we naar het buitenland verhuizen?"),
     ("Dentist", "The dentist found two cavities and a broken tooth; the treatment is spread over three visits.", "¿Cuántas visitas al dentista necesito?", "Hoeveel bezoeken aan de tandarts heb ik nodig?"),
     ("Office coffee", "The coffee machine in the office broke; we buy a new one and share the beans cost.", "¿Qué pasó con la cafetera de la oficina?", "Wat is er met het koffieapparaat op kantoor gebeurd?"),
     ("Birthday party", "For the birthday we rent a hall, invite thirty guests and order pizza and balloons.", "¿Cuántos invitados vienen a la fiesta de cumpleaños?", "Hoeveel gasten komen er naar het verjaardagsfeest?"),
     ("Holiday flights", "The flights for the summer holiday are booked; the hotel near the beach still needs a deposit.", "¿Qué falta pagar para las vacaciones de verano?", "Wat moet er nog betaald worden voor de zomervakantie?"),
     ("Rent increase", "The landlord raises the rent by ten percent; we ask a lawyer whether that is allowed.", "¿Puede el casero subir el alquiler tanto?", "Mag de verhuurder de huur zo veel verhogen?"),
     ("Football training", "The football club moves training to Tuesday evening because the field is flooded.", "¿Por qué cambió el día del entrenamiento de fútbol?", "Waarom is de voetbaltraining verplaatst?"),
     ("Grandmother care", "Grandmother cannot live alone any more; we visit a care home and ask about a room.", "¿Dónde va a vivir la abuela?", "Waar gaat oma wonen?"),
     ("Website launch", "The new website goes online next month; the photos and the shop page are not ready.", "¿Qué falta para lanzar la página web?", "Wat ontbreekt er nog voor de lancering van de website?"),
     ("Recycling", "The town collects plastic and paper separately from January; glass goes to the container.", "¿Cómo se separa la basura a partir de enero?", "Hoe scheiden we het afval vanaf januari?"),
     ("Piano tuning", "The old piano sounds wrong; the tuner comes once a year and charges a fixed price.", "¿Cada cuánto viene el afinador del piano?", "Hoe vaak komt de pianostemmer?"),
     ("Neighbourhood party", "The street party needs tables, chairs and music; everyone brings a dish to share.", "¿Qué trae cada uno a la fiesta del barrio?", "Wat neemt iedereen mee naar het buurtfeest?"),
    ]

    private static let english = ["How much is the moving van?", "When does the builder fix the roof?", "Which nurse do we hire?", "What do we buy for the puppy?",
      "What flavour is the wedding cake?", "When are the receipts due for the taxes?", "Who pays for the fence?", "When do parents sign the form for the museum trip?",
      "What does the screen repair cost?", "When is the flu vaccine?", "Do we switch car insurance?", "Which singers are missing for Christmas?",
      "How many parking places does the bicycle lane take?", "Which appliance is replaced in the kitchen?", "What about my stolen passport?",
      "Which day are the swimming lessons?", "Why did the electricity bill double?", "Where is the next book club?", "What happens to the children if we move abroad?",
      "How many dentist visits?", "What happened to the coffee machine?", "How many guests at the birthday?", "What is still to pay for the holiday?",
      "Can the landlord raise the rent?", "Why did football training move?", "Where will grandmother live?", "What is missing for the website?",
      "How do we sort plastic and paper?", "How often does the tuner come?", "What does everyone bring to the street party?"]
}
