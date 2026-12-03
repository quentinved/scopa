import Foundation

// What each App Store screenshot says above the frame. The first three show in search
// results, so they carry the pitch: what the game is, the road through Italy, and every
// way to play from the lobby.
//
// `*word*` in a headline is drawn in terracotta. French keeps vous, and Italian, Spanish,
// German and Portuguese tu, tú, du and você, as the app does. Apple reads caption text for
// search, so each language's says the words its keywords chase (escoba, escova).

struct Caption {
    let headline: String
    let line: String
}

struct Frame {
    /// The raw shot in Artwork/Screenshots this frame is built on, and the one standing in
    /// for it in a set shot before it existed.
    let shot: String
    var fallback: String? = nil
    /// The framed file's name; the App Store orders a set by it, as text, so the number is
    /// padded to two digits or the tenth would land second.
    let name: String
    let captions: [String: Caption]
}

let frames: [Frame] = [
    Frame(shot: "1-table", name: "01-table", captions: [
        "en-US": Caption(headline: "Italy’s *favorite* card game",
                         line: "Play against bots, friends or the world"),
        "en-GB": Caption(headline: "Italy’s *favourite* card game",
                         line: "Play against bots, friends or the world"),
        "fr-FR": Caption(headline: "Le jeu de cartes *préféré* des Italiens",
                         line: "Contre des bots, vos amis ou le monde entier"),
        "it": Caption(headline: "Il gioco di carte *più amato* d’Italia",
                      line: "Contro i bot, gli amici o tutto il mondo"),
        "en-AU": Caption(headline: "Italy’s *favourite* card game",
                         line: "Play against bots, friends or the world"),
        "en-CA": Caption(headline: "Italy’s *favourite* card game",
                         line: "Play against bots, friends or the world"),
        "es": Caption(headline: "El juego de cartas *favorito* de Italia",
                      line: "Contra bots, amigos o el mundo entero"),
        "de": Caption(headline: "Italiens *liebstes* Kartenspiel",
                      line: "Gegen Bots, Freunde oder die ganze Welt"),
        "pt-BR": Caption(headline: "O jogo de cartas *favorito* da Itália",
                         line: "Contra bots, amigos ou o mundo inteiro"),
    ]),
    Frame(shot: "9-campaign", name: "02-campaign", captions: [
        "en": Caption(headline: "A journey through *Italy*",
                      line: "120 tables, region by region"),
        "fr-FR": Caption(headline: "Un voyage à travers *l’Italie*",
                         line: "120 tables, de région en région"),
        "it": Caption(headline: "Un viaggio attraverso *l’Italia*",
                      line: "120 tavoli, di regione in regione"),
        "es": Caption(headline: "Un viaje por *Italia*",
                      line: "120 mesas, región a región"),
        "de": Caption(headline: "Eine Reise durch *Italien*",
                      line: "120 Tische, Region für Region"),
        "pt-BR": Caption(headline: "Uma viagem pela *Itália*",
                         line: "120 mesas, região por região"),
    ]),
    Frame(shot: "5-lobby", name: "03-lobby", captions: [
        "en": Caption(headline: "Play at *your own pace*",
                      line: "Online, the campaign, or a quick game in one tap"),
        "fr-FR": Caption(headline: "Jouez *à votre rythme*",
                         line: "En ligne, campagne ou partie rapide en un geste"),
        "it": Caption(headline: "Gioca *coi tuoi tempi*",
                      line: "Online, campagna o partita veloce in un tocco"),
        "es": Caption(headline: "Juega *a tu ritmo*",
                      line: "En línea, campaña o partida rápida en un toque"),
        "de": Caption(headline: "Spiel *in deinem Tempo*",
                      line: "Online, Kampagne oder schnelle Partie mit einem Tipp"),
        "pt-BR": Caption(headline: "Jogue *no seu ritmo*",
                         line: "Online, campanha ou partida rápida em um toque"),
    ]),
    Frame(shot: "4-ranked", name: "04-ranked", captions: [
        "en": Caption(headline: "Take on *real players*",
                      line: "From Bronze all the way to Gran Maestro"),
        "fr-FR": Caption(headline: "Affrontez de *vrais joueurs*",
                         line: "Du Bronze jusqu’au Gran Maestro"),
        "it": Caption(headline: "Sfida *giocatori veri*",
                      line: "Dal Bronzo fino al Gran Maestro"),
        "es": Caption(headline: "Reta a *jugadores reales*",
                      line: "Del Bronce hasta el Gran Maestro"),
        "de": Caption(headline: "Fordere *echte Spieler* heraus",
                      line: "Von Bronze bis zum Gran Maestro"),
        "pt-BR": Caption(headline: "Desafie *jogadores reais*",
                         line: "Do Bronze até o Gran Maestro"),
    ]),
    Frame(shot: "10-wheel", name: "05-wheel", captions: [
        "en": Caption(headline: "A free spin *every day*",
                      line: "Denari, packs and the gran premio to win"),
        "fr-FR": Caption(headline: "Un tour de roue *offert chaque jour*",
                         line: "Des deniers, des paquets et le gran premio à gagner"),
        "it": Caption(headline: "Un giro di ruota *gratis ogni giorno*",
                      line: "Denari, pacchetti e il gran premio da vincere"),
        "es": Caption(headline: "Un giro gratis *cada día*",
                      line: "Denari, sobres y el gran premio por ganar"),
        "de": Caption(headline: "Jeden Tag *ein Gratis-Dreh*",
                      line: "Denari, Päckchen und der Gran Premio zu gewinnen"),
        "pt-BR": Caption(headline: "Um giro grátis *todo dia*",
                         line: "Denari, pacotes e o gran premio para ganhar"),
    ]),
    Frame(shot: "8-friends", fallback: "3-teams", name: "06-friends", captions: [
        "en": Caption(headline: "Play with *friends*",
                      line: "Same room or far apart, 2 to 4 players"),
        "fr-FR": Caption(headline: "Jouez *entre amis*",
                         line: "Côte à côte ou à distance, de 2 à 4 joueurs"),
        "it": Caption(headline: "Gioca con gli *amici*",
                      line: "Vicini o lontani, da 2 a 4 giocatori"),
        "es": Caption(headline: "Juega con *amigos*",
                      line: "Juntos o a distancia, de 2 a 4 jugadores"),
        "de": Caption(headline: "Spiel mit *Freunden*",
                      line: "Am selben Tisch oder weit weg, 2 bis 4 Spieler"),
        "pt-BR": Caption(headline: "Jogue com *amigos*",
                         line: "Lado a lado ou à distância, de 2 a 4 jogadores"),
    ]),
    Frame(shot: "6-shop", name: "07-shop", captions: [
        "en": Caption(headline: "Dress the table *your way*",
                      line: "Cloths, companions and more to collect"),
        "fr-FR": Caption(headline: "Habillez la table *à\u{00A0}votre goût*",
                         line: "Tapis, compagnons et bien plus à collectionner"),
        "it": Caption(headline: "Vesti il tavolo *a modo tuo*",
                      line: "Panni, compagni e molto altro da collezionare"),
        "es": Caption(headline: "Viste la mesa *a\u{00A0}tu manera*",
                      line: "Tapetes, compañeros y mucho más por coleccionar"),
        "de": Caption(headline: "Gestalte den Tisch *nach deinem Stil*",
                      line: "Spieltücher, Begleiter und mehr zum Sammeln"),
        "pt-BR": Caption(headline: "Decore a mesa *do\u{00A0}seu jeito*",
                         line: "Feltros, companheiros e muito mais para colecionar"),
    ]),
    Frame(shot: "2-coach", name: "08-coach", captions: [
        "en": Caption(headline: "Learn *as you play*",
                      line: "A coach explains every card in your hand"),
        "fr-FR": Caption(headline: "Apprenez *en jouant*",
                         line: "Un coach vous explique chaque carte de votre main"),
        "it": Caption(headline: "Impara *giocando*",
                      line: "Un maestro ti spiega ogni carta che hai in mano"),
        "es": Caption(headline: "Aprende *jugando*",
                      line: "Un tutor te explica cada carta de tu mano"),
        "de": Caption(headline: "Lerne *beim Spielen*",
                      line: "Ein Coach erklärt jede Karte auf deiner Hand"),
        "pt-BR": Caption(headline: "Aprenda *jogando*",
                         line: "Um tutor explica cada carta da sua mão"),
    ]),
    Frame(shot: "11-album", name: "09-album", captions: [
        "en": Caption(headline: "Collect *every card*",
                      line: "Twelve volumes, each in a deck of its own"),
        "fr-FR": Caption(headline: "Collectionnez *toutes les cartes*",
                         line: "Douze volumes, chacun dans son propre jeu"),
        "it": Caption(headline: "Colleziona *tutte le carte*",
                      line: "Dodici volumi, ognuno con il suo mazzo"),
        "es": Caption(headline: "Colecciona *todas las cartas*",
                      line: "Doce volúmenes, cada uno con su propia baraja"),
        "de": Caption(headline: "Sammle *jede Karte*",
                      line: "Zwölf Bände, jeder mit eigenem Kartendeck"),
        "pt-BR": Caption(headline: "Colecione *todas as cartas*",
                         line: "Doze volumes, cada um com seu próprio baralho"),
    ]),
    Frame(shot: "7-rules", name: "10-rules", captions: [
        "en": Caption(headline: "New to *Scopa*?",
                      line: "The rules in one minute, then deal"),
        "fr-FR": Caption(headline: "Vous découvrez *la Scopa*\u{00A0}?",
                         line: "Les règles en une minute, et c’est parti"),
        "it": Caption(headline: "Mai giocato *a scopa*?",
                      line: "Le regole in un minuto, e si gioca"),
        "es": Caption(headline: "¿No conoces la *Scopa*?",
                      line: "Si sabes jugar a la escoba, ya casi la tienes"),
        "de": Caption(headline: "Neu bei *Scopa*?",
                      line: "Die Regeln in einer Minute, dann wird gegeben"),
        "pt-BR": Caption(headline: "Nunca jogou *Scopa*?",
                         line: "Se você joga escova, já quase sabe jogar"),
    ]),
]

/// Store locales framed from another locale's shots: en-GB, en-AU and en-CA are the English
/// app, captioned in British spelling where it differs; fr-CA is the French app, es-MX the
/// Spanish one.
let borrowedShots = ["en-GB": "en-US", "en-AU": "en-US", "en-CA": "en-US", "fr-CA": "fr-FR", "es-MX": "es-ES"]

extension Frame {
    /// The locale's own caption, else its language's ("en", "es", "de"), else the caption of
    /// the locale whose shots it borrows (fr-CA reads fr-FR's).
    func caption(for locale: String) -> Caption? {
        captions[locale] ?? captions[String(locale.prefix(2))] ?? borrowedShots[locale].flatMap { captions[$0] }
    }
}
