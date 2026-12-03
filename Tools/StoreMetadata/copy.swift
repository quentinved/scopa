import Foundation

// The App Store listing, in the six languages the app speaks and eleven store locales. Kept
// here rather than in the web form so the wording is reviewable and can be pushed again after
// an edit. `Tools/push-metadata.sh --check` checks it offline.
//
// Search reads the name, subtitle and keywords of a locale together and never repeats a
// word, so a keyword already in the name or subtitle is a wasted slot. Each storefront also
// reads a second locale: France and Italy read en-GB, the US reads es-MX (and fr-FR),
// Canada reads en-CA and fr-CA, Australia en-AU and en-GB. en-GB is here for its keyword
// field, which carries Italian terms the it locale had no room for. en-AU and en-CA are the
// English listing with their own keywords; fr-CA is the French one; es-MX is the Spanish one
// for Latin America and the US, with its own subtitle and keywords.
//
// Never put "app", "free" (gratis, gratuit, kostenlos, grátis) or another game's brand in a
// keyword field; a related game's generic name (briscola, escoba, escova) is fine.

struct Listing {
    let locale: String
    let name: String
    let subtitle: String        // 30 characters
    let promotional: String     // 170 characters
    let keywords: String        // 100 characters, comma separated, no spaces after commas
    let description: String     // 4000 characters
}

let privacyURL = "https://scopa-ladder.quentin-vedrenne.workers.dev/privacy"

// Apple wants the support link to answer a question, not restate the privacy policy.
// Served by the same Worker; `SCOPA_SUPPORT_URL` still overrides it.
let defaultSupportURL = "https://scopa-ladder.quentin-vedrenne.workers.dev/support"

// AdMob reads the marketing URL as the developer website and crawls app-ads.txt at its
// host. A workers.dev host is under a public suffix, so the file lives on the real domain:
// public/app-ads.txt in the quentinvedrenne.fr repo.
let marketingURL = "https://quentinvedrenne.com"

let englishPromotional = "Play Scopa with friends on one phone, around a table or from anywhere. Take on real players in ranked, or learn against gentle bots with a coach at your side."

let englishDescription = """
Forty cards, four on the table, and one question every turn: what can you take?

Scopa is the game Italy plays at the kitchen table. Learned in a round, and decided as much by what you leave behind as by what you take.

WAYS TO PLAY
• Quick game — sit down against a bot in one tap. Three strengths, from a gentle opponent to one that counts the deck alongside you.
• Pass the phone — friends and bots take turns on a single device.
• Nearby — open a table and the people around you join over Wi-Fi and Bluetooth. No accounts, no internet.
• A friend anywhere — invite them through Game Center, or agree on a code word and both type it in.
• Ranked — a free ladder. Everybody plays the same daily deal, so the luck is identical and only the play tells you apart.

Two to four players, head to head or in pairs.

THE SCORING, IN FULL
Most cards, most coins, the settebello and primiera — and a point every time you sweep the table. Count primiera the classic way or by sevens, whichever your family plays.

A COACH, IF YOU WANT ONE
Switch it on and it tells you what each card in your hand would do, and what the player before you just did to the table. Switch it off and it never says a word. When the game ends, a reading of how you played: the moves that were best, the ones that were close, and where a point slipped away.

SOMETHING TO PLAY FOR
Denari for every game, and a shop of felts, card backs and table marks to spend them on. Cosmetic only — nothing in it changes a hand.

Five decks: the house Riviera, plus Napoli, Piacenza, Bergamo and an aged Pergamena.

English, French, Italian, Spanish, German and Portuguese throughout. iPhone and iPad. Free, with ads between games. No account, no sign-up.
"""

let spanishPromotional = "Juega a la scopa con amigos en un mismo teléfono, alrededor de una mesa o a distancia. Reta a jugadores reales en clasificatoria, o aprende contra bots con un tutor."

let spanishDescription = """
Cuarenta cartas, cuatro sobre la mesa y una pregunta en cada turno: ¿qué te puedes llevar?

La scopa es el juego de cartas de las mesas de cocina italianas, prima hermana de la escoba. Se aprende en una ronda, y se decide tanto por lo que dejas como por lo que te llevas.

FORMAS DE JUGAR
• Partida rápida: siéntate frente a un bot con un toque. Tres niveles, desde un rival tranquilo hasta uno que cuenta la baraja a la par que tú.
• Pasa el teléfono: amigos y bots se turnan en un mismo dispositivo.
• Cerca: abre una mesa y quienes estén a tu alrededor se unen por Wi-Fi y Bluetooth. Sin cuentas, sin internet.
• Un amigo en cualquier parte: invítalo por Game Center, o elige con él una palabra clave y que la escriban los dos.
• Clasificatoria: una liga gratuita. Todos juegan el mismo reparto del día, así que la suerte es idéntica y solo el juego marca la diferencia.

De dos a cuatro jugadores, mano a mano o por parejas.

LA PUNTUACIÓN COMPLETA
Más cartas, más oros, el settebello y la primiera, y un punto cada vez que barres la mesa. Cuenta la primiera a la clásica o por sietes, como se juegue en tu casa.

UN TUTOR, SI LO QUIERES
Actívalo y te dice qué haría cada carta de tu mano, y qué acaba de hacer en la mesa el jugador anterior. Desactívalo y no dice ni una palabra. Al terminar la partida, un repaso de tu juego: las mejores jugadas, las que estuvieron cerca y dónde se te escapó un punto.

ALGO POR LO QUE JUGAR
Denari en cada partida, y una tienda de tapetes, reversos y emblemas en la que gastarlos. Solo estética: nada de eso cambia una mano.

Cinco barajas: la Riviera de la casa, más Napoli, Piacenza, Bergamo y una Pergamena envejecida.

En español, inglés, francés, italiano, alemán y portugués. iPhone y iPad. Gratis, con anuncios entre partidas. Sin cuenta, sin registro.
"""

let germanDescription = """
Vierzig Karten, vier auf dem Tisch und bei jedem Zug eine Frage: Was kannst du nehmen?

Scopa ist das Kartenspiel, das Italien am Küchentisch spielt. In einer Runde gelernt, und entschieden wird es ebenso durch das, was du liegen lässt, wie durch das, was du nimmst.

SO WIRD GESPIELT
• Schnelle Partie – mit einem Tipp gegen einen Bot. Drei Stärken, vom gemütlichen Gegner bis zu einem, der das Deck mit dir mitzählt.
• Handy weitergeben – Freunde und Bots spielen abwechselnd auf einem Gerät.
• In der Nähe – eröffne einen Tisch, und wer um dich herum ist, setzt sich per WLAN und Bluetooth dazu. Ohne Konto, ohne Internet.
• Ein Freund, egal wo – lade ihn über Game Center ein, oder verabredet ein Codewort und gebt es beide ein.
• Rangliste – eine kostenlose Liga. Alle spielen dieselben Karten des Tages: Das Glück ist für alle gleich, nur das Spiel entscheidet.

Zwei bis vier Spieler, einer gegen einen oder zu zweit im Team.

DIE GANZE WERTUNG
Die meisten Karten, die meisten Münzen, der Settebello und die Primiera – und ein Punkt jedes Mal, wenn du den Tisch abräumst. Zähl die Primiera klassisch oder nach Siebenern, ganz wie bei euch zu Hause.

EIN COACH, WENN DU WILLST
Schalt ihn ein, und er sagt dir, was jede Karte auf deiner Hand bewirken würde und was der Spieler vor dir gerade auf dem Tisch angerichtet hat. Schalt ihn aus, und er sagt kein Wort. Nach der Partie eine Auswertung deines Spiels: die besten Züge, die knappen und wo dir ein Punkt entwischt ist.

ETWAS, WOFÜR ES SICH LOHNT
Denari für jede Partie und ein Laden mit Spieltüchern, Kartenrücken und Abzeichen, um sie auszugeben. Rein kosmetisch: Nichts davon verändert eine Hand.

Fünf Kartendecks: das hauseigene Riviera, dazu Napoli, Piacenza, Bergamo und ein vergilbtes Pergamena.

Durchgehend auf Deutsch, Englisch, Französisch, Italienisch, Spanisch und Portugiesisch. iPhone und iPad. Kostenlos, mit Werbung zwischen den Partien. Ohne Konto, ohne Anmeldung.
"""

let portugueseDescription = """
Quarenta cartas, quatro na mesa e uma pergunta a cada vez: o que dá para levar?

A scopa é o jogo de cartas das mesas de cozinha da Itália, prima da escova. Aprende-se em uma rodada, e ela se decide tanto pelo que você deixa quanto pelo que você leva.

JEITOS DE JOGAR
• Partida rápida — sente-se diante de um bot com um toque. Três níveis, do adversário tranquilo ao que conta o baralho junto com você.
• Passe o celular — amigos e bots se revezam no mesmo aparelho.
• Por perto — abra uma mesa e quem estiver ao seu redor entra por Wi-Fi e Bluetooth. Sem conta, sem internet.
• Um amigo em qualquer lugar — convide pelo Game Center, ou combinem uma palavra-chave e digitem os dois.
• Ranqueada — um ranking gratuito. Todo mundo joga as mesmas cartas do dia: a sorte é igual para todos, e só o jogo faz a diferença.

De dois a quatro jogadores, um contra um ou em duplas.

A PONTUAÇÃO COMPLETA
Mais cartas, mais ouros, o settebello e a primiera — e um ponto cada vez que você limpa a mesa. Conte a primiera do jeito clássico ou pelos setes, como se joga na sua casa.

UM TUTOR, SE VOCÊ QUISER
Ligue e ele diz o que cada carta da sua mão faria, e o que o jogador antes de você acabou de fazer na mesa. Desligue e ele não diz mais nada. No fim da partida, uma leitura do seu jogo: as melhores jogadas, as que chegaram perto e onde um ponto escapou.

ALGO PELO QUE JOGAR
Denari a cada partida, e uma loja de feltros, versos e emblemas para gastá-los. Só visual: nada ali muda uma mão.

Cinco baralhos: o Riviera da casa, mais Napoli, Piacenza, Bergamo e um Pergamena envelhecido.

Em português, inglês, francês, italiano, espanhol e alemão. iPhone e iPad. Grátis, com anúncios entre as partidas. Sem conta, sem cadastro.
"""

let frenchPromotional = "Jouez à la Scopa entre amis sur un seul téléphone, autour d'une table ou à distance. Affrontez de vrais joueurs en classé, ou apprenez contre des bots avec un coach."

let frenchDescription = """
Quarante cartes, quatre sur la table, et une question à chaque tour : que pouvez-vous prendre ?

La Scopa, c'est le jeu de cartes des tablées italiennes, celui qu'on sort en famille après le repas. On l'apprend en une manche, et la victoire se joue autant sur ce que vous laissez que sur ce que vous ramassez.

MODES DE JEU
• Partie rapide — affrontez un bot d'un simple toucher. Trois niveaux, de l'adversaire débonnaire à celui qui compte les cartes aussi bien que vous.
• Sur un seul téléphone — amis et bots jouent chacun leur tour sur le même appareil.
• À proximité — ouvrez une table et les joueurs autour de vous la rejoignent en Wi-Fi et Bluetooth. Sans compte, sans Internet.
• Avec un ami, où qu'il soit — invitez-le via Game Center, ou choisissez ensemble un mot secret et tapez-le tous les deux.
• Classé — un classement gratuit. Tout le monde joue la même donne du jour : la chance est la même pour tous, seul votre talent fait la différence.

De deux à quatre joueurs, en tête-à-tête ou en équipes.

TOUT LE DÉCOMPTE
Le plus de cartes, le plus de deniers, le settebello et la primiera — plus un point à chaque scopa, quand vous videz la table. La primiera se compte à la classique ou aux sept, selon vos habitudes.

UN COACH, SI VOUS LE SOUHAITEZ
Activé, il vous dit ce que ferait chaque carte de votre main, et ce que votre adversaire vient de jouer. Désactivé, il se tait. En fin de partie, une analyse de votre jeu : les meilleurs coups, ceux qui l'étaient presque, et les points qui vous ont échappé.

DE QUOI SE FAIRE PLAISIR
Des deniers à chaque partie, à dépenser en boutique : tapis, dos de cartes et emblèmes. Purement cosmétique : rien n'influence la donne.

Cinq jeux de cartes : la Riviera de la maison, plus Napoli, Piacenza, Bergamo et une Pergamena patinée.

Entièrement en français, en anglais, en italien, en espagnol, en allemand et en portugais. iPhone et iPad. Gratuit, avec des publicités entre les parties. Sans compte, sans inscription.
"""

let listings: [Listing] = [
    Listing(
        locale: "en-US",
        name: "Scopa Bella: Italian Card Game",
        subtitle: "Play with friends or online",
        promotional: englishPromotional,
        keywords: "scopone,briscola,settebello,napoletane,cirulla,multiplayer,offline,classic,2 player,family,nearby",
        description: englishDescription),

    Listing(
        locale: "en-GB",
        name: "Scopa Bella: Italian Card Game",
        subtitle: "Play with friends or online",
        promotional: englishPromotional,
        keywords: "multiplayer,offline,classic,2 player,family,carte,giochi,cirulla,napoletane,scopone,scientifico",
        description: englishDescription),

    Listing(
        locale: "en-AU",
        name: "Scopa Bella: Italian Card Game",
        subtitle: "Play with mates or online",
        promotional: englishPromotional,
        keywords: "briscola,settebello,tressette,piacentine,trevisane,pass,hotseat,bots,nearby,local,strategy,puzzle",
        description: englishDescription),

    Listing(
        locale: "en-CA",
        name: "Scopa Bella: Italian Card Game",
        subtitle: "Play with friends or online",
        promotional: englishPromotional,
        keywords: "scopone,briscola,settebello,napoletane,cirulla,multiplayer,offline,classic,2 player,family,nearby",
        description: englishDescription),

    Listing(
        locale: "fr-FR",
        name: "Scopa Bella : Jeu de cartes",
        subtitle: "Entre amis, en ligne ou seul",
        promotional: frenchPromotional,
        keywords: "italien,jeux,scopone,briscola,settebello,napolitaines,multijoueur,hors,deux,joueurs,famille,local",
        description: frenchDescription),

    // Quebec reads the same French; Canada indexes it beside en-CA, so its keywords add the
    // French terms en-CA cannot hold.
    Listing(
        locale: "fr-CA",
        name: "Scopa Bella : Jeu de cartes",
        subtitle: "Entre amis, en ligne ou seul",
        promotional: frenchPromotional,
        keywords: "italien,jeux,scopone,briscola,settebello,cirulla,multijoueur,hors,deux,joueurs,famille,classique",
        description: frenchDescription),

    Listing(
        locale: "it",
        name: "Scopa Bella: Gioco di Carte",
        subtitle: "Gioca con amici, online o solo",
        promotional: "Gioca a scopa con gli amici sullo stesso telefono, attorno a un tavolo o a distanza. Sfida giocatori veri in classificata, o impara contro i bot con il maestro accanto.",
        keywords: "scopone,scientifico,briscola,settebello,napoletane,giochi,multiplayer,offline,cirulla,2 giocatori",
        description: """
        Quaranta carte, quattro sul tavolo, e una domanda a ogni turno: cosa puoi prendere?

        La scopa è il gioco che in Italia si fa al tavolo di cucina. Si impara in una mano, e si decide tanto per quello che lasci quanto per quello che prendi.

        MODI DI GIOCARE
        • Partita veloce — siediti contro un bot con un tocco. Tre livelli, dall'avversario tranquillo a quello che conta il mazzo insieme a te.
        • Passa il telefono — amici e bot giocano a turno sullo stesso dispositivo.
        • Qui vicino — apri un tavolo e chi ti sta intorno entra via Wi-Fi e Bluetooth. Senza account, senza Internet.
        • Un amico ovunque — invitalo da Game Center, oppure mettetevi d'accordo su una parola e digitatela entrambi.
        • Classificata — una classifica gratuita. Tutti giocano la stessa mano del giorno: la fortuna è identica, decide solo il gioco.

        Da due a quattro giocatori, uno contro uno o a coppie.

        IL PUNTEGGIO, PER INTERO
        Carte, denari, settebello e primiera — e un punto ogni volta che fai scopa. La primiera si conta alla classica o a sette, come si usa da voi.

        UN MAESTRO, SE LO VUOI
        Accendilo e ti dice cosa farebbe ogni carta in mano, e cosa ha appena fatto al tavolo chi ha giocato prima di te. Spegnilo e non dice più una parola. A fine partita, una lettura del tuo gioco: le mosse migliori, quelle vicine, e dove è scappato un punto.

        QUALCOSA PER CUI GIOCARE
        Denari a ogni partita, e un negozio di panni, dorsi e segnaposti dove spenderli. Solo estetica: niente cambia una mano.

        Cinque mazzi: la Riviera della casa, più Napoli, Piacenza, Bergamo e una Pergamena invecchiata.

        Italiano, inglese, francese, spagnolo, tedesco e portoghese ovunque. iPhone e iPad. Gratis, con pubblicità tra una partita e l'altra. Senza account, senza registrazione.
        """),

    // Spain knows the game's cousin, la escoba: the subtitle says so, and "15" in the keywords
    // meets it for "escoba del 15".
    Listing(
        locale: "es-ES",
        name: "Scopa Bella: Juego de cartas",
        subtitle: "La escoba italiana, con amigos",
        promotional: spanishPromotional,
        keywords: "baraja,naipes,española,brisca,quince,15,multijugador,sin conexión,dos jugadores,familia,settebello",
        description: spanishDescription),

    // Latin America and the US Spanish speakers: the same Spanish, "escoba" moved into the
    // keywords to make room for "en línea" in the subtitle.
    Listing(
        locale: "es-MX",
        name: "Scopa Bella: Juego de cartas",
        subtitle: "Juega con amigos o en línea",
        promotional: spanishPromotional,
        keywords: "escoba,baraja,naipes,italiana,brisca,15,multijugador,sin internet,2 jugadores,familia,clásico",
        description: spanishDescription),

    Listing(
        locale: "de-DE",
        name: "Scopa Bella: Kartenspiel",
        subtitle: "Mit Freunden, online & offline",
        promotional: "Spiel Scopa mit Freunden auf einem Handy, am selben Tisch oder aus der Ferne. Miss dich in der Rangliste mit echten Spielern oder lerne gegen Bots mit einem Coach.",
        keywords: "italienisch,italien,karten,scopone,briscola,settebello,mehrspieler,zu zweit,familie,klassiker,bots",
        description: germanDescription),

    // Brazil plays escova (de 15), the same family: it leads the keywords.
    Listing(
        locale: "pt-BR",
        name: "Scopa Bella: Jogo de Cartas",
        subtitle: "Jogue com amigos ou online",
        promotional: "Jogue scopa com amigos no mesmo celular, ao redor de uma mesa ou à distância. Desafie jogadores reais na ranqueada, ou aprenda contra bots com um tutor ao lado.",
        keywords: "escova,escopa,baralho,italiano,bisca,multijogador,offline,dois jogadores,família,clássico,15",
        description: portugueseDescription),
]
