import Foundation

// "What's New in This Version" for the App Store, one entry per version, keyed by the
// version string exactly as App Store Connect prints it. A version with no entry here is
// refused, so one release's notes can never land on the next.
//
// The listing's voice, shorter: a thank-you line, then a line per change, the best first.
// Most people read three lines before the "more" fold. French says "vous", Italian "tu",
// Spanish "tú", German "du", Portuguese "você". en-AU/en-CA copy en-US, fr-CA fr-FR.
// Never mention the passphrases, and leave the rating prompt out.

let releaseNotes: [String: [String: String]] = [
    "1.8": [
        "en-US": """
        Thank you for playing Scopa Bella! Home for the holidays: a new region at the end of the road, and a coal-black table in the shop.

        • Le Feste, six new tables from Christmas Eve to the Epifania: Zia Rosetta's dinner, Nonna Pina's tombola, a rematch for Zio Peppino, ten minutes to midnight on San Silvestro, and last of all La Befana, who knows your hand. It opens with 276 stars.
        • Carbone, a new table in coal black: buy it in the shop for 150 denari, or win it from La Befana herself.
        """,

        "en-GB": """
        Thank you for playing Scopa Bella! Home for the holidays: a new region at the end of the road, and a coal-black table in the shop.

        • Le Feste, six new tables from Christmas Eve to the Epifania: Zia Rosetta's dinner, Nonna Pina's tombola, a rematch for Zio Peppino, ten minutes to midnight on San Silvestro, and last of all La Befana, who knows your hand. It opens with 276 stars.
        • Carbone, a new table in coal black: buy it in the shop for 150 denari, or win it from La Befana herself.
        """,

        "fr-FR": """
        Merci de jouer à Scopa Bella ! À la maison pour les fêtes : une nouvelle région au bout de la route, et une table noir charbon en boutique.

        • Le Feste, six nouvelles tables du réveillon de Noël à l'Epifania : le dîner de Zia Rosetta, la tombola de Nonna Pina, la revanche de Zio Peppino, minuit moins dix à San Silvestro et, pour finir, La Befana, qui connaît votre main. La région s'ouvre avec 276 étoiles.
        • Carbone, une nouvelle table noir charbon : achetez-la en boutique pour 150 deniers, ou gagnez-la face à La Befana en personne.
        """,

        "it": """
        Grazie di giocare a Scopa Bella! A casa per le feste: una nuova regione in fondo alla strada, e un tavolo nero carbone in negozio.

        • Le Feste, sei nuovi tavoli dalla Vigilia all'Epifania: il cenone di Zia Rosetta, la tombola di Nonna Pina, la rivincita di Zio Peppino, dieci minuti a mezzanotte a San Silvestro e, per ultima, La Befana, che conosce le tue carte. Si apre con 276 stelle.
        • Carbone, un nuovo tavolo nero carbone: compralo in negozio per 150 denari, o vincilo contro La Befana in persona.
        """,

        "en-AU": """
        Thank you for playing Scopa Bella! Home for the holidays: a new region at the end of the road, and a coal-black table in the shop.

        • Le Feste, six new tables from Christmas Eve to the Epifania: Zia Rosetta's dinner, Nonna Pina's tombola, a rematch for Zio Peppino, ten minutes to midnight on San Silvestro, and last of all La Befana, who knows your hand. It opens with 276 stars.
        • Carbone, a new table in coal black: buy it in the shop for 150 denari, or win it from La Befana herself.
        """,

        "en-CA": """
        Thank you for playing Scopa Bella! Home for the holidays: a new region at the end of the road, and a coal-black table in the shop.

        • Le Feste, six new tables from Christmas Eve to the Epifania: Zia Rosetta's dinner, Nonna Pina's tombola, a rematch for Zio Peppino, ten minutes to midnight on San Silvestro, and last of all La Befana, who knows your hand. It opens with 276 stars.
        • Carbone, a new table in coal black: buy it in the shop for 150 denari, or win it from La Befana herself.
        """,

        "fr-CA": """
        Merci de jouer à Scopa Bella ! À la maison pour les fêtes : une nouvelle région au bout de la route, et une table noir charbon en boutique.

        • Le Feste, six nouvelles tables du réveillon de Noël à l'Epifania : le dîner de Zia Rosetta, la tombola de Nonna Pina, la revanche de Zio Peppino, minuit moins dix à San Silvestro et, pour finir, La Befana, qui connaît votre main. La région s'ouvre avec 276 étoiles.
        • Carbone, une nouvelle table noir charbon : achetez-la en boutique pour 150 deniers, ou gagnez-la face à La Befana en personne.
        """,

        "es-ES": """
        ¡Gracias por jugar a Scopa Bella! En casa por las fiestas: una nueva región al final del camino, y una mesa negro carbón en la tienda.

        • Le Feste, seis mesas nuevas de Nochebuena a la Epifania: la cena de Zia Rosetta, la tombola de Nonna Pina, la revancha de Zio Peppino, diez minutos para la medianoche en San Silvestro y, por último, La Befana, que conoce tu mano. Se abre con 276 estrellas.
        • Carbone, una nueva mesa negro carbón: cómprala en la tienda por 150 denari, o gánasela a La Befana en persona.
        """,

        "es-MX": """
        ¡Gracias por jugar a Scopa Bella! En casa por las fiestas: una nueva región al final del camino, y una mesa negro carbón en la tienda.

        • Le Feste, seis mesas nuevas de Nochebuena a la Epifania: la cena de Zia Rosetta, la tombola de Nonna Pina, la revancha de Zio Peppino, diez minutos para la medianoche en San Silvestro y, por último, La Befana, que conoce tu mano. Se abre con 276 estrellas.
        • Carbone, una nueva mesa negro carbón: cómprala en la tienda por 150 denari, o gánasela a La Befana en persona.
        """,

        "de-DE": """
        Danke, dass du Scopa Bella spielst! Über die Feiertage zu Hause: eine neue Region am Ende der Reise und ein kohlschwarzer Tisch im Laden.

        • Le Feste, sechs neue Tische von Heiligabend bis zur Epifania: Zia Rosettas Festessen, Nonna Pinas Tombola, die Revanche für Zio Peppino, zehn vor Mitternacht an San Silvestro und zuletzt La Befana, die dein Blatt kennt. Die Region öffnet sich mit 276 Sternen.
        • Carbone, ein neuer Tisch in Kohlschwarz: Kauf ihn im Laden für 150 Denari, oder gewinn ihn gegen La Befana persönlich.
        """,

        "pt-BR": """
        Obrigado por jogar Scopa Bella! Em casa para as festas: uma nova região no fim da estrada, e uma mesa preto carvão na loja.

        • Le Feste, seis mesas novas da véspera de Natal à Epifania: a ceia de Zia Rosetta, a tombola de Nonna Pina, a revanche de Zio Peppino, dez minutos para a meia-noite em San Silvestro e, por último, La Befana, que conhece a sua mão. A região se abre com 276 estrelas.
        • Carbone, uma nova mesa preto carvão: compre na loja por 150 denari, ou ganhe da própria La Befana.
        """,
    ],

    "1.7": [
        "en-US": """
        Thank you for playing Scopa Bella! A fourth road over the sea, wins in a row against the bots, and two new albums.

        • For everyone who finished the road: eighteen more tables, from Genova's quay to New York. Aboard, every table is one you have never played: il baro sees your hand, Hugo sits across from you, and the bosses you beat are waiting at the ship's ball.
        • Quick games against the bots now count your wins in a row: every win pays a little more than the last, and every fifth leaves a pack in the album.
        • Two more albums: Carretto, painted like a Sicilian cart with the paladins for its court, and Vetrata, a church window in leaded glass.
        • Campione is now the last stop on the road, with the points you still need, and a Gran Maestro's season ladder opens on the Gran Maestro tab.
        • Scopa Bella now speaks Spanish, German and Brazilian Portuguese too.
        """,

        "en-GB": """
        Thank you for playing Scopa Bella! A fourth road over the sea, wins in a row against the bots, and two new albums.

        • For everyone who finished the road: eighteen more tables, from Genova's quay to New York. Aboard, every table is one you have never played: il baro sees your hand, Hugo sits across from you, and the bosses you beat are waiting at the ship's ball.
        • Quick games against the bots now count your wins in a row: every win pays a little more than the last, and every fifth leaves a pack in the album.
        • Two more albums: Carretto, painted like a Sicilian cart with the paladins for its court, and Vetrata, a church window in leaded glass.
        • Campione is now the last stop on the road, with the points you still need, and a Gran Maestro's season ladder opens on the Gran Maestro tab.
        • Scopa Bella now speaks Spanish, German and Brazilian Portuguese too.
        """,

        "fr-FR": """
        Merci de jouer à Scopa Bella ! Une quatrième route par-delà la mer, les victoires de suite contre les bots, et deux nouveaux albums.

        • Pour ceux qui ont fini la route : dix-huit tables de plus, du quai de Gênes jusqu'à New York. À bord, chaque table est inédite : il baro voit votre main, Hugo s'assoit en face de vous, et les boss déjà battus vous attendent au bal du paquebot.
        • Les parties rapides contre les bots comptent maintenant vos victoires de suite : chaque victoire rapporte un peu plus que la précédente, et chaque cinquième laisse un paquet dans l'album.
        • Deux albums de plus : Carretto, peint comme une charrette sicilienne avec les paladins pour figures, et Vetrata, un vitrail d'église serti de plomb.
        • Campione est maintenant la dernière étape de la route, avec les points qu'il vous reste à gagner, et le classement de la saison d'un Gran Maestro s'ouvre sur l'onglet Gran Maestro.
        • Scopa Bella parle désormais aussi espagnol, allemand et portugais du Brésil.
        """,

        "it": """
        Grazie di giocare a Scopa Bella! Una quarta strada oltre il mare, le vittorie di fila contro i bot, e due nuovi album.

        • Per chi ha finito la strada: diciotto tavoli in più, dal molo di Genova fino a New York. A bordo, ogni tavolo è uno che non hai mai giocato: il baro vede la tua mano, Hugo ti siede di fronte, e i boss che hai battuto ti aspettano al ballo della nave.
        • Le partite veloci contro i bot ora contano le tue vittorie di fila: ogni vittoria vale un po' più della precedente, e ogni quinta lascia un pacchetto nell'album.
        • Altri due album: Carretto, dipinto come un carretto siciliano con i paladini per figure, e Vetrata, una vetrata di chiesa in vetro e piombo.
        • Campione ora è l'ultima tappa della strada, con i punti che ti mancano, e la classifica della stagione di un Gran Maestro si apre sulla scheda Gran Maestro.
        • Scopa Bella ora parla anche spagnolo, tedesco e portoghese brasiliano.
        """,

        "en-AU": """
        Thank you for playing Scopa Bella! A fourth road over the sea, wins in a row against the bots, and two new albums.

        • For everyone who finished the road: eighteen more tables, from Genova's quay to New York. Aboard, every table is one you have never played: il baro sees your hand, Hugo sits across from you, and the bosses you beat are waiting at the ship's ball.
        • Quick games against the bots now count your wins in a row: every win pays a little more than the last, and every fifth leaves a pack in the album.
        • Two more albums: Carretto, painted like a Sicilian cart with the paladins for its court, and Vetrata, a church window in leaded glass.
        • Campione is now the last stop on the road, with the points you still need, and a Gran Maestro's season ladder opens on the Gran Maestro tab.
        • Scopa Bella now speaks Spanish, German and Brazilian Portuguese too.
        """,

        "en-CA": """
        Thank you for playing Scopa Bella! A fourth road over the sea, wins in a row against the bots, and two new albums.

        • For everyone who finished the road: eighteen more tables, from Genova's quay to New York. Aboard, every table is one you have never played: il baro sees your hand, Hugo sits across from you, and the bosses you beat are waiting at the ship's ball.
        • Quick games against the bots now count your wins in a row: every win pays a little more than the last, and every fifth leaves a pack in the album.
        • Two more albums: Carretto, painted like a Sicilian cart with the paladins for its court, and Vetrata, a church window in leaded glass.
        • Campione is now the last stop on the road, with the points you still need, and a Gran Maestro's season ladder opens on the Gran Maestro tab.
        • Scopa Bella now speaks Spanish, German and Brazilian Portuguese too.
        """,

        "fr-CA": """
        Merci de jouer à Scopa Bella ! Une quatrième route par-delà la mer, les victoires de suite contre les bots, et deux nouveaux albums.

        • Pour ceux qui ont fini la route : dix-huit tables de plus, du quai de Gênes jusqu'à New York. À bord, chaque table est inédite : il baro voit votre main, Hugo s'assoit en face de vous, et les boss déjà battus vous attendent au bal du paquebot.
        • Les parties rapides contre les bots comptent maintenant vos victoires de suite : chaque victoire rapporte un peu plus que la précédente, et chaque cinquième laisse un paquet dans l'album.
        • Deux albums de plus : Carretto, peint comme une charrette sicilienne avec les paladins pour figures, et Vetrata, un vitrail d'église serti de plomb.
        • Campione est maintenant la dernière étape de la route, avec les points qu'il vous reste à gagner, et le classement de la saison d'un Gran Maestro s'ouvre sur l'onglet Gran Maestro.
        • Scopa Bella parle désormais aussi espagnol, allemand et portugais du Brésil.
        """,

        "es-ES": """
        ¡Gracias por jugar a Scopa Bella! Ahora en español, con un cuarto camino al otro lado del mar, victorias seguidas contra los bots y dos álbumes nuevos.

        • Scopa Bella ya habla español, y también alemán y portugués de Brasil.
        • Para todos los que terminaron el camino: dieciocho mesas más, del muelle de Genova a Nueva York. A bordo, cada mesa es una que nunca has jugado: il baro ve tu mano, Hugo se sienta frente a ti, y los jefes que venciste te esperan en el baile del barco.
        • Las partidas rápidas contra los bots ahora cuentan tus victorias seguidas: cada victoria paga un poco más que la anterior, y cada quinta deja un sobre en el álbum.
        • Dos álbumes más: Carretto, pintado como un carro siciliano con los paladines como figuras, y Vetrata, un vitral de iglesia emplomado.
        • Campione es ahora la última parada del camino, con los puntos que aún te faltan, y la clasificación de la temporada de un Gran Maestro se abre en la pestaña Gran Maestro.
        """,

        "es-MX": """
        ¡Gracias por jugar a Scopa Bella! Ahora en español, con un cuarto camino al otro lado del mar, victorias seguidas contra los bots y dos álbumes nuevos.

        • Scopa Bella ya habla español, y también alemán y portugués de Brasil.
        • Para todos los que terminaron el camino: dieciocho mesas más, del muelle de Genova a Nueva York. A bordo, cada mesa es una que nunca has jugado: il baro ve tu mano, Hugo se sienta frente a ti, y los jefes que venciste te esperan en el baile del barco.
        • Las partidas rápidas contra los bots ahora cuentan tus victorias seguidas: cada victoria paga un poco más que la anterior, y cada quinta deja un sobre en el álbum.
        • Dos álbumes más: Carretto, pintado como un carro siciliano con los paladines como figuras, y Vetrata, un vitral de iglesia emplomado.
        • Campione es ahora la última parada del camino, con los puntos que aún te faltan, y la clasificación de la temporada de un Gran Maestro se abre en la pestaña Gran Maestro.
        """,

        "de-DE": """
        Danke, dass du Scopa Bella spielst! Jetzt auf Deutsch, mit einer vierten Reise übers Meer, Siegen in Folge gegen die Bots und zwei neuen Alben.

        • Scopa Bella spricht jetzt Deutsch, dazu Spanisch und brasilianisches Portugiesisch.
        • Für alle, die die Reise beendet haben: achtzehn weitere Tische, vom Kai in Genova bis nach New York. An Bord ist jeder Tisch einer, den du noch nie gespielt hast: Il baro sieht dein Blatt, Hugo sitzt dir gegenüber, und die Bosse, die du geschlagen hast, warten auf dem Ball an Bord.
        • Schnelle Partien gegen die Bots zählen jetzt deine Siege in Folge: Jeder Sieg bringt etwas mehr als der vorige, und jeder fünfte legt ein Päckchen ins Album.
        • Zwei weitere Alben: Carretto, bemalt wie ein sizilianischer Karren, mit den Paladinen als Bildkarten, und Vetrata, ein Kirchenfenster aus Bleiglas.
        • Campione ist jetzt die letzte Station der Reise, mit den Punkten, die dir noch fehlen, und die Saison-Rangliste eines Gran Maestro öffnet sich im Tab Gran Maestro.
        """,

        "pt-BR": """
        Obrigado por jogar Scopa Bella! Agora em português, com uma quarta estrada além-mar, vitórias seguidas contra os bots e dois álbuns novos.

        • O Scopa Bella agora fala português do Brasil, além de espanhol e alemão.
        • Para quem terminou a estrada: mais dezoito mesas, do cais de Genova até Nova York. A bordo, cada mesa é uma que você nunca jogou: il baro vê a sua mão, Hugo senta à sua frente, e os chefões que você venceu esperam no baile do navio.
        • As partidas rápidas contra os bots agora contam suas vitórias seguidas: cada vitória paga um pouco mais que a anterior, e cada quinta deixa um pacote no álbum.
        • Mais dois álbuns: Carretto, pintado como uma carroça siciliana com os paladinos como figuras, e Vetrata, um vitral de igreja com chumbo.
        • Campione agora é a última parada da estrada, com os pontos que ainda faltam, e o ranking da temporada de um Gran Maestro abre na aba Gran Maestro.
        """,
    ],

    "1.6": [
        "en-US": """
        Thank you for playing Scopa Bella! Sixty new campaign tables with a boss at the end of every region, lives, three boosters, and a puzzle a day.

        • Ten new regions past Lombardia, from Emilia-Romagna to Monte Bianco, then home to Genova for its own game, Cirulla. Each ends at a boss: Nonna Pina, Fra Leone, Nessuno, even the Bora. Some tables are hard, some easy, a few just silly.
        • Five lives in the campaign: a loss costs one, a win never does, and one comes back every twenty minutes. Beat a boss, or watch a short video, and they come back sooner.
        • Three boosters for campaign games: Undo your last play, a Hint for the best card, a Peek at the deck. More for a few denari, or free for a short video.
        • A puzzle a day on the back of today's deal, where the obvious move loses.
        • Postcards for the games worth telling, and a widget for your home screen.
        • Cirulla, Genoa's own game, at your own tables too.
        • The cloth's light follows the hour, and Caldarroste joins the songs for November.
        • The Campioni, the season's top ten Gran Maestri, now have a place of their own on the ladder.
        • Online comes first in the lobby, today's deal and the weekly bonus share one panel where the day's card waits for you, and the album has a door of its own.
        """,

        "en-GB": """
        Thank you for playing Scopa Bella! Sixty new campaign tables with a boss at the end of every region, lives, three boosters, and a puzzle a day.

        • Ten new regions past Lombardia, from Emilia-Romagna to Monte Bianco, then home to Genova for its own game, Cirulla. Each ends at a boss: Nonna Pina, Fra Leone, Nessuno, even the Bora. Some tables are hard, some easy, a few just silly.
        • Five lives in the campaign: a loss costs one, a win never does, and one comes back every twenty minutes. Beat a boss, or watch a short video, and they come back sooner.
        • Three boosters for campaign games: Undo your last play, a Hint for the best card, a Peek at the deck. More for a few denari, or free for a short video.
        • A puzzle a day on the back of today's deal, where the obvious move loses.
        • Postcards for the games worth telling, and a widget for your home screen.
        • Cirulla, Genoa's own game, at your own tables too.
        • The cloth's light follows the hour, and Caldarroste joins the songs for November.
        • The Campioni, the season's top ten Gran Maestri, now have a place of their own on the ladder.
        • Online comes first in the lobby, today's deal and the weekly bonus share one panel where the day's card waits for you, and the album has a door of its own.
        """,

        "fr-FR": """
        Merci de jouer à Scopa Bella ! Soixante nouvelles tables de campagne avec un boss au bout de chaque région, des vies, trois bonus, et une énigme par jour.

        • Dix nouvelles régions après la Lombardia, de l'Émilie-Romagne au Mont Blanc, puis retour à Gênes pour son jeu à elle, la Cirulla. Chacune se termine par un boss : Nonna Pina, Fra Leone, Nessuno, et même la Bora. Des tables dures, d'autres faciles, et quelques-unes loufoques.
        • Cinq vies dans la campagne : une défaite en coûte une, une victoire jamais, et une vie revient toutes les vingt minutes. Un boss battu ou une courte vidéo les fait revenir plus vite.
        • Trois bonus pour les parties de campagne : Annuler votre dernier coup, un Conseil pour la meilleure carte, un Coup d'œil au talon. D'autres pour quelques deniers, ou gratuits contre une courte vidéo.
        • Une énigme par jour au dos de la donne du jour, où le coup évident perd.
        • Des cartes postales pour les parties qui méritent d'être racontées, et un widget pour votre écran d'accueil.
        • La Cirulla, le jeu de Gênes, aussi à vos propres tables.
        • La lumière du tapis suit l'heure, et Caldarroste rejoint les chansons pour novembre.
        • Les Campioni, les dix meilleurs Gran Maestri de la saison, ont maintenant leur place à eux dans le classement.
        • En ligne passe en tête du salon, la donne du jour et le bonus de la semaine partagent un panneau où la carte du jour vous attend, et l'album a sa propre porte.
        """,

        "it": """
        Grazie di giocare a Scopa Bella! Sessanta nuovi tavoli di campagna con un boss alla fine di ogni regione, le vite, tre aiuti, e un enigma al giorno.

        • Dieci nuove regioni dopo la Lombardia, dall'Emilia-Romagna al Monte Bianco, e poi di nuovo a Genova per il suo gioco, la Cirulla. Ognuna finisce con un boss: Nonna Pina, Fra Leone, Nessuno, perfino la Bora. Tavoli duri, altri facili, e qualcuno proprio sciocco.
        • Cinque vite nella campagna: una sconfitta ne costa una, una vittoria mai, e ne torna una ogni venti minuti. Un boss battuto o un breve video le fanno tornare prima.
        • Tre aiuti per le partite di campagna: Annulla l'ultima giocata, un Consiglio per la carta migliore, una Sbirciata al mazzo. Altri per qualche denaro, o gratis con un breve video.
        • Un enigma al giorno sul retro della smazzata del giorno, dove la mossa ovvia perde.
        • Cartoline per le partite da raccontare, e un widget per la tua schermata Home.
        • La Cirulla, il gioco di Genova, anche ai tuoi tavoli.
        • La luce del tappeto segue l'ora, e Caldarroste si aggiunge alle canzoni per novembre.
        • I Campioni, i dieci migliori Gran Maestri della stagione, ora hanno un posto tutto loro in classifica.
        • Online viene per primo nella sala, la smazzata del giorno e il bonus della settimana stanno in un solo riquadro dove ti aspetta la carta del giorno, e l'album ha una porta tutta sua.
        """,
    ],

    "1.5": [
        "en-US": """
        Thank you for playing Scopa Bella! A new top to the ladder, a Maestro you can beat, and a campaign almost twice as long.

        • Gran Maestro, after Maestro I: no divisions, only points, with no ceiling. The season's ten best with 300 points or more are its Campioni, on a board of their own. A laurel medal, an app icon and 2,200 denari a season.
        • Maestro can be beaten: the house no longer counts the cards still to come or plays a perfect last hand.
        • Twenty-four more campaign tables past Roma. In Toscana you start two points behind, in Puglia one round decides, in Sardegna every hand is face up, and in Lombardia you play three games in a row.
        • Your record, in Settings: every game you finish, your best ones, and the score against each friend and each bot.
        • Clearer ranked numbers: one line for the next division and the next prize, and medals that fit their place.
        """,

        "en-GB": """
        Thank you for playing Scopa Bella! A new top to the ladder, a Maestro you can beat, and a campaign almost twice as long.

        • Gran Maestro, after Maestro I: no divisions, only points, with no ceiling. The season's ten best with 300 points or more are its Campioni, on a board of their own. A laurel medal, an app icon and 2,200 denari a season.
        • Maestro can be beaten: the house no longer counts the cards still to come or plays a perfect last hand.
        • Twenty-four more campaign tables past Roma. In Toscana you start two points behind, in Puglia one round decides, in Sardegna every hand is face up, and in Lombardia you play three games in a row.
        • Your record, in Settings: every game you finish, your best ones, and the score against each friend and each bot.
        • Clearer ranked numbers: one line for the next division and the next prize, and medals that fit their place.
        """,

        "fr-FR": """
        Merci de jouer à Scopa Bella ! Un nouveau sommet au classement, un Maestro à votre portée, et une campagne presque deux fois plus longue.

        • Gran Maestro, après Maestro I : plus de divisions, seulement des points, sans plafond. Les dix meilleurs de la saison avec 300 points ou plus sont ses Campioni, sur un classement rien qu'à eux. Une médaille de laurier, une icône et 2 200 deniers par saison.
        • Maestro peut être battu : la maison ne compte plus les cartes qui restent à venir et ne joue plus une dernière main parfaite.
        • Vingt-quatre tables de campagne de plus après Roma. En Toscana vous partez avec deux points de retard, en Puglia une seule manche décide, en Sardegna toutes les mains sont visibles, et en Lombardia vous jouez trois parties d'affilée.
        • Votre palmarès, dans les Réglages : chaque partie terminée, vos meilleures, et le score contre chaque ami et chaque bot.
        • Un classé plus clair : une seule ligne pour la prochaine division et la prochaine récompense, et des médailles à leur juste taille.
        """,

        "it": """
        Grazie di giocare a Scopa Bella! Una nuova vetta in classifica, un Maestro battibile, e una campagna lunga quasi il doppio.

        • Gran Maestro, dopo Maestro I: niente divisioni, solo punti, senza tetto. I dieci migliori della stagione con almeno 300 punti sono i suoi Campioni, con una classifica tutta loro. Una medaglia d'alloro, un'icona e 2.200 denari a stagione.
        • Maestro si può battere: la casa non conta più le carte ancora da uscire e non gioca più un'ultima mano perfetta.
        • Ventiquattro tavoli di campagna in più dopo Roma. In Toscana parti con due punti di svantaggio, in Puglia decide una sola smazzata, in Sardegna tutte le mani sono scoperte, e in Lombardia giochi tre partite di fila.
        • Il tuo palmarès, nelle Impostazioni: ogni partita che finisci, le tue migliori, e il punteggio contro ogni amico e ogni bot.
        • Classificata più chiara: una sola riga per la prossima divisione e il prossimo premio, e medaglie della giusta misura.
        """,
    ],

    "1.4": [
        "en-US": """
        Thank you for playing Scopa Bella! A real duo in ranked, six new albums, and steadier games with friends.

        • Ranked duo now looks for another pair to play. Five seconds in, the house offers to play you instead.
        • Lost the connection mid-game? Reconnect puts you back in your seat, and Rejoin waits in the lobby if the app was closed.
        • Inviting a friend from your Game Center list works again.
        • Playing in teams with friends? Tap a player to make them your partner.
        • A Match found moment before every ranked game. The house counts 15 games a day, plays stronger as your league climbs, and shows the same league to both players of a duo.
        • The house plays a little gentler from Gold to Diamond, and goes easier after a few losses in a row.
        • Albums V to X: Maiolica, the forty cards as painted majolica, with a new song, the Faenza mazurka, for whoever fills it. Mosaico, set in Ravenna tesserae, with a gold Tessere frame for your badge. Carnevale, a Venetian carnival print, with phrases to say from behind a mask. Intarsio, inlaid in Sorrento wood, with the Cubi table cloth. Merletto, worked in Burano lace, with Trina lace for your badge. And Tarocchi, a gilded Visconti tarot, with an app icon in gold leaf. The later albums hide their good cards better and better, so each takes longer to fill.
        • Tap a pack in the album to see what is inside: every card it can hold, rarest first, with the real odds of each.
        • Oro: the rarer the card, the rarer its gold, the settebello hardest of all. The last card you are missing always comes out gold, and gold cards stand out on every deck.
        • Perla, after Oro: fill Oro and the forty cards come round once more in mother-of-pearl. A Velluto pack for each suit, and Madreperla, a pearl finish for every card you play, for the whole of it.
        • Trades cost more, and the settebello now only comes out of a pack.
        • Finish today's deal and a card goes into your album, with better odds when you win. Every seventh day in a row brings a whole pack.
        • Going ad free now pays 10,000 denari and a Reliquia pack. Every owner also gets 2,000 more as a thank-you, a crest by the purse, a shop under the stars and an app icon of their own. Already bought it? It is all waiting.
        • Bags of denari hold far more: 2,500, 12,000 and 30,000, for the same price.
        • Double winnings has its own ticket in the shop, and you can start a run right from the end of a game.
        • Shorter campaign games, 5 to 8 points, and a Try it button for every new rule.
        • A clearer lobby with a bigger logo, and a podium on today's ladder while it waits for its first player.
        • Your own music keeps playing when you open the game.
        • Gentle reminders when the wheel, the week or the season is waiting for you.
        • The app tells you when a new version is out, and your app icon can be changed from Settings.
        • Fixes: bought no ads and still saw ads? That is fixed. "Your turn" now waits until your cards are in your hand, the last card of a hand or a round is always shown, a tap during a card reveal shows the card instead of skipping it, the cloth sits better behind the shop and menus, a scopa that takes the settebello shows both, your Scopa! flourish shows on friends' phones, and no button hides under the banner.
        """,

        "en-GB": """
        Thank you for playing Scopa Bella! A real duo in ranked, six new albums, and steadier games with friends.

        • Ranked duo now looks for another pair to play. Five seconds in, the house offers to play you instead.
        • Lost the connection mid-game? Reconnect puts you back in your seat, and Rejoin waits in the lobby if the app was closed.
        • Inviting a friend from your Game Center list works again.
        • Playing in teams with friends? Tap a player to make them your partner.
        • A Match found moment before every ranked game. The house counts 15 games a day, plays stronger as your league climbs, and shows the same league to both players of a duo.
        • The house plays a little gentler from Gold to Diamond, and goes easier after a few losses in a row.
        • Albums V to X: Maiolica, the forty cards as painted majolica, with a new song, the Faenza mazurka, for whoever fills it. Mosaico, set in Ravenna tesserae, with a gold Tessere frame for your badge. Carnevale, a Venetian carnival print, with phrases to say from behind a mask. Intarsio, inlaid in Sorrento wood, with the Cubi table cloth. Merletto, worked in Burano lace, with Trina lace for your badge. And Tarocchi, a gilded Visconti tarot, with an app icon in gold leaf. The later albums hide their good cards better and better, so each takes longer to fill.
        • Tap a pack in the album to see what is inside: every card it can hold, rarest first, with the real odds of each.
        • Oro: the rarer the card, the rarer its gold, the settebello hardest of all. The last card you are missing always comes out gold, and gold cards stand out on every deck.
        • Perla, after Oro: fill Oro and the forty cards come round once more in mother-of-pearl. A Velluto pack for each suit, and Madreperla, a pearl finish for every card you play, for the whole of it.
        • Trades cost more, and the settebello now only comes out of a pack.
        • Finish today's deal and a card goes into your album, with better odds when you win. Every seventh day in a row brings a whole pack.
        • Going ad free now pays 10,000 denari and a Reliquia pack. Every owner also gets 2,000 more as a thank-you, a crest by the purse, a shop under the stars and an app icon of their own. Already bought it? It is all waiting.
        • Bags of denari hold far more: 2,500, 12,000 and 30,000, for the same price.
        • Double winnings has its own ticket in the shop, and you can start a run right from the end of a game.
        • Shorter campaign games, 5 to 8 points, and a Try it button for every new rule.
        • A clearer lobby with a bigger logo, and a podium on today's ladder while it waits for its first player.
        • Your own music keeps playing when you open the game.
        • Gentle reminders when the wheel, the week or the season is waiting for you.
        • The app tells you when a new version is out, and your app icon can be changed from Settings.
        • Fixes: bought no ads and still saw ads? That is fixed. "Your turn" now waits until your cards are in your hand, the last card of a hand or a round is always shown, a tap during a card reveal shows the card instead of skipping it, the cloth sits better behind the shop and menus, a scopa that takes the settebello shows both, your Scopa! flourish shows on friends' phones, and no button hides under the banner.
        """,

        "fr-FR": """
        Merci de jouer à Scopa Bella ! Un vrai duo en classé, six nouveaux albums, et des parties entre amis plus solides.

        • Le duo classé cherche maintenant une autre paire à affronter. Au bout de cinq secondes, la maison vous propose de jouer contre elle.
        • La connexion lâche en pleine partie ? Se reconnecter vous remet à votre place, et Revenir vous attend à l'accueil si l'app a été fermée.
        • Inviter un ami depuis votre liste Game Center fonctionne à nouveau.
        • Vous jouez en équipes avec des amis ? Touchez un joueur pour en faire votre partenaire.
        • Un moment Adversaires trouvés avant chaque partie classée. La maison compte 15 parties par jour, joue plus fort à mesure que votre ligue monte, et montre la même ligue aux deux joueurs d'un duo.
        • La maison joue un peu plus doucement de l'Or au Diamant, et vous ménage après quelques défaites d'affilée.
        • Albums V à X : Maiolica, les quarante cartes en majolique peinte, avec une nouvelle chanson, la mazurka Faenza, pour qui le complète. Mosaico, en tesselles de Ravenne, avec un cadre d'or Tessere pour votre badge. Carnevale, une estampe du carnaval de Venise, avec des répliques à lancer derrière un masque. Intarsio, en marqueterie de Sorrente, avec le tapis Cubi. Merletto, en dentelle de Burano, avec la dentelle Trina pour votre badge. Et Tarocchi, un tarot Visconti doré, avec une icône à la feuille d'or. Chaque nouvel album cache un peu mieux ses belles cartes que le précédent : il est plus long à compléter.
        • Touchez un paquet dans l'album pour voir ce qu'il contient : toutes les cartes possibles, des plus rares aux plus courantes, avec la vraie chance de chacune.
        • Oro : plus la carte est rare, plus son or l'est, le settebello étant le plus difficile de tous. La dernière carte qui vous manque sort toujours dorée, et les cartes dorées se voient sur tous les jeux.
        • Perla, après Oro : complétez Oro et les quarante cartes reviennent en nacre. Un paquet Velluto pour chaque couleur, et Madreperla, une finition nacrée pour toutes vos cartes, pour l'album entier.
        • Les échanges coûtent plus cher, et le settebello ne sort plus que d'un paquet.
        • Finissez la donne du jour et une carte rejoint votre album, avec plus de chances quand vous gagnez. Chaque septième jour d'affilée apporte un paquet entier.
        • Passer sans pub rapporte maintenant 10 000 deniers et un paquet Reliquia. Et chaque propriétaire reçoit 2 000 deniers de plus pour le remercier, un blason près de sa bourse, une boutique sous les étoiles et une icône rien qu'à lui. Déjà acheté ? Tout vous attend.
        • Les bourses de deniers sont bien plus remplies : 2 500, 12 000 et 30 000, au même prix.
        • Les gains doublés ont leur propre ticket dans la boutique, et vous pouvez lancer une série dès la fin d'une partie.
        • Des parties de campagne plus courtes, de 5 à 8 points, et un bouton Essayer pour chaque nouvelle règle.
        • Un accueil plus clair avec un logo plus grand, et un podium sur le classement du jour en attendant son premier joueur.
        • Votre propre musique continue quand vous ouvrez le jeu.
        • De petits rappels quand la roue, la semaine ou la saison vous attendent.
        • L'app vous prévient quand une nouvelle version sort, et l'icône se change depuis les Réglages.
        • Corrections : vous aviez l'achat sans pub et voyiez encore des pubs ? C'est réparé. « À vous » attend maintenant que vos cartes soient en main, la dernière carte d'une main ou d'une manche est toujours montrée, toucher une carte pendant sa révélation la montre au lieu de la passer, le tapis s'accorde mieux derrière la boutique et les menus, une scopa qui prend le settebello montre les deux, votre animation de Scopa ! s'affiche chez vos amis, et plus aucun bouton ne se cache sous la bannière.
        """,

        "it": """
        Grazie di giocare a Scopa Bella! Un vero duo in classificata, sei nuovi album, e partite con gli amici più solide.

        • Il duo in classificata ora cerca un'altra coppia da sfidare. Dopo cinque secondi la casa ti propone di giocare contro di lei.
        • La connessione salta a metà partita? Riconnettiti ti rimette al tuo posto, e Rientra ti aspetta nella schermata iniziale se l'app è stata chiusa.
        • Invitare un amico dalla tua lista Game Center funziona di nuovo.
        • Giochi a squadre con gli amici? Tocca un giocatore per farlo tuo compagno.
        • Il momento Avversari trovati prima di ogni partita in classificata. La casa conta 15 partite al giorno, gioca più forte man mano che la tua lega sale, e mostra la stessa lega a tutti e due i giocatori di un duo.
        • La casa gioca un po' più morbida dall'Oro al Diamante, e ti va più leggera dopo qualche sconfitta di fila.
        • Album dal V al X: Maiolica, le quaranta carte in maiolica dipinta, con una canzone nuova, la mazurka Faenza, per chi lo completa. Mosaico, in tessere di Ravenna, con una cornice d'oro Tessere per il tuo stemma. Carnevale, una stampa del carnevale di Venezia, con frasi da dire da dietro la maschera. Intarsio, in legno intarsiato di Sorrento, con il tappeto Cubi. Merletto, punto per punto come a Burano, con il merletto Trina per il tuo stemma. E Tarocchi, un mazzo dei Visconti tutto d'oro, con un'icona in foglia d'oro. Ogni album nuovo nasconde le carte buone un po' meglio del precedente, quindi ci vuole sempre più tempo a completarlo.
        • Tocca un pacchetto nell'album per vedere cosa c'è dentro: tutte le carte possibili, dalle più rare, con la vera probabilità di ognuna.
        • Oro: più la carta è rara, più è raro il suo oro, e il settebello è il più difficile di tutti. L'ultima carta che ti manca esce sempre dorata, e le carte dorate si vedono su ogni mazzo.
        • Perla, dopo Oro: completa Oro e le quaranta carte tornano in madreperla. Un pacchetto Velluto per ogni seme, e Madreperla, una finitura perlata per tutte le tue carte, per l'album intero.
        • Gli scambi costano di più, e il settebello esce solo dai pacchetti.
        • Finisci la smazzata del giorno e una carta entra nel tuo album, con più possibilità quando vinci. Ogni settimo giorno di fila arriva un pacchetto intero.
        • Togliere la pubblicità ora ti regala 10.000 denari e un pacchetto Reliquia. E chi ce l'ha riceve 2.000 denari in più per ringraziamento, un medaglione accanto al borsellino, un negozio sotto le stelle e un'icona tutta sua. L'avevi già comprato? Ti aspetta tutto.
        • I sacchetti di denari sono molto più pieni: 2.500, 12.000 e 30.000, allo stesso prezzo.
        • Le vincite doppie hanno un biglietto tutto loro nel negozio, e puoi iniziare una serie subito alla fine di una partita.
        • Partite della campagna più corte, da 5 a 8 punti, e un pulsante Prova per ogni regola nuova.
        • Una schermata iniziale più chiara con un logo più grande, e un podio sulla classifica del giorno mentre aspetta il primo giocatore.
        • La tua musica continua a suonare quando apri il gioco.
        • Piccoli promemoria quando la ruota, la settimana o la stagione ti aspettano.
        • L'app ti avvisa quando esce una nuova versione, e l'icona si cambia dalle Impostazioni.
        • Correzioni: avevi tolto la pubblicità e la vedevi ancora? È sistemato. «Tocca a te» ora aspetta che le carte siano in mano, l'ultima carta di una mano o di un giro si vede sempre, un tocco durante la rivelazione di una carta la mostra invece di saltarla, il tappeto sta meglio dietro il negozio e i menu, una scopa che prende il settebello li mostra entrambi, la tua animazione di Scopa! compare sui telefoni degli amici, e nessun pulsante si nasconde più sotto il banner.
        """,
    ],

    "1.3.1": [
        "en-US": """
        Thank you for playing Scopa Bella! The rules are easier to learn now.

        • A clearer How to play: it starts with how to win in four steps, then follows a game in the order it is played, with a short tip for each rule worth remembering.
        • Fix: a video offer (free denari in the shop, an extra turn of the wheel, double winnings after a game) could do nothing once the app had been open a long while. It plays now.
        • Fix: in Settings, a medal and a badge frame no longer run over your name.
        """,

        "en-GB": """
        Thank you for playing Scopa Bella! The rules are easier to learn now.

        • A clearer How to play: it starts with how to win in four steps, then follows a game in the order it is played, with a short tip for each rule worth remembering.
        • Fix: a video offer (free denari in the shop, an extra turn of the wheel, double winnings after a game) could do nothing once the app had been open a long while. It plays now.
        • Fix: in Settings, a medal and a badge frame no longer run over your name.
        """,

        "fr-FR": """
        Merci de jouer à Scopa Bella ! Les règles s'apprennent plus facilement.

        • Un « Comment jouer » plus clair : il commence par comment gagner, en quatre étapes, puis suit une partie dans l'ordre où elle se joue, avec une courte astuce pour chaque règle à retenir.
        • Au pluriel, on dit maintenant « scopas » et non plus « scope ».
        • Correction : une vidéo proposée (deniers offerts dans la boutique, un tour de roue en plus, gains doublés après une partie) pouvait ne rien faire quand l'app était ouverte depuis longtemps. Elle se lance désormais.
        • Correction : dans les Réglages, une médaille et un cadre sur votre badge ne débordent plus sur votre nom.
        """,

        "it": """
        Grazie di giocare a Scopa Bella! Ora le regole si imparano più facilmente.

        • Un «Come si gioca» più chiaro: comincia da come si vince, in quattro passi, poi segue una partita nell'ordine in cui si gioca, con un breve consiglio per ogni regola da ricordare.
        • Correzione: un video proposto (denari in regalo nel negozio, un giro di ruota in più, vincite doppie dopo una partita) poteva non fare nulla quando l'app era aperta da tanto. Ora parte.
        • Correzione: nelle Impostazioni, una medaglia e una cornice sul tuo stemma non coprono più il tuo nome.
        """,
    ],

    "1.3": [
        "en-US": """
        Thank you for playing Scopa Bella! A brighter icon, and more denari from every game.

        • Going ad free now pays you too: 2,000 denari once, and half as much again on every game you finish, for good. Already bought it? Your 2,000 are waiting.
        • New in the shop, Double winnings: for 250 denari, your next 10 games pay twice. Buy another run and they add up.
        • A brighter emerald icon on your home screen, with the name written bigger.
        • The Platinum medal has a touch of teal, so it no longer looks like Silver.
        • Fix: the red "Scopa!" band no longer stays on the table after a sweep.
        """,

        "en-GB": """
        Thank you for playing Scopa Bella! A brighter icon, and more denari from every game.

        • Going ad free now pays you too: 2,000 denari once, and half as much again on every game you finish, for good. Already bought it? Your 2,000 are waiting.
        • New in the shop, Double winnings: for 250 denari, your next 10 games pay twice. Buy another run and they add up.
        • A brighter emerald icon on your home screen, with the name written bigger.
        • The Platinum medal has a touch of teal, so it no longer looks like Silver.
        • Fix: the red "Scopa!" band no longer stays on the table after a sweep.
        """,

        "fr-FR": """
        Merci de jouer à Scopa Bella ! Une icône plus vive, et plus de deniers à chaque partie.

        • L'achat sans pub vous rapporte aussi : 2\u{202F}000 deniers une fois, puis moitié plus à chaque partie terminée, pour de bon. Déjà acheté ? Vos 2\u{202F}000 deniers vous attendent.
        • Nouveau dans la boutique, Gains doublés : pour 250 deniers, vos 10 prochaines parties paient deux fois. Achetez-en une autre série et elles s'ajoutent.
        • Une icône vert émeraude plus vive sur votre écran d'accueil, avec le nom écrit plus grand.
        • La médaille Platine prend une touche de bleu-vert, pour ne plus ressembler à l'Argent.
        • Correction : le bandeau rouge « Scopa ! » ne reste plus sur la table après une scopa.
        """,

        "it": """
        Grazie di giocare a Scopa Bella! Un'icona più viva, e più denari da ogni partita.

        • L'acquisto senza pubblicità ora ti ripaga anche: 2.000 denari una volta, poi metà in più a ogni partita finita, per sempre. L'avevi già comprato? I tuoi 2.000 denari ti aspettano.
        • Novità nel negozio, Vincite doppie: con 250 denari le tue prossime 10 partite pagano il doppio. Comprane un'altra serie e si sommano.
        • Un'icona verde smeraldo più viva nella schermata Home, con il nome scritto più grande.
        • La medaglia Platino prende un tocco di verde acqua, così non sembra più d'Argento.
        • Correzione: la fascia rossa «Scopa!» non resta più sul tavolo dopo una scopa.
        """,
    ],

    "1.2.1": [
        "en-US": """
        Thank you for playing Scopa Bella! A new region on the road, and a table that celebrates with you.

        • Piemonte joins the campaign: six tables from Torino to the Mole Antonelliana, between Liguria and Napoli, and the Wine seat mark at the end. Every star you had won is kept.
        • A proper "Scopa!": a broom sweeps the cloth, the word stamps down in gold, and the phone feels it. The settebello, re bello, napola and asso piglia tutto get their own moments too.
        • A new Game Center achievement, Tre Sette: hold three sevens in one hand.
        • The ranked card shows your points and how many more the next division needs.
        • The ranked road pays on the way up: denari at three stops inside every division, and a pack in your album at the top of it, once a season. Its message now comes once, after the game's result.
        • Tap a card twice to play it, even one you had already picked up.
        • New players choose between the coach and a plain table on their first visit.
        • One more turn of the wheel each day, for a short video, after the free one.
        • A new setting to hide the tag in the corner of the table that recaps each move.
        • At a table with friends, each sweep now plays the flourish its player chose, not only yours.
        • The no-ads purchase now shows its price in your own currency.
        • Ads stay away from your cards, the no-ads page and a pack being opened.
        • Fixes: a card no longer stays stuck in the air when a call interrupts a drag, quick taps no longer count a game twice or put a stake down twice, a tap that lands with the clock no longer plays two moves, and the shop scrolls more smoothly.
        """,

        "en-GB": """
        Thank you for playing Scopa Bella! A new region on the road, and a table that celebrates with you.

        • Piemonte joins the campaign: six tables from Torino to the Mole Antonelliana, between Liguria and Napoli, and the Wine seat mark at the end. Every star you had won is kept.
        • A proper "Scopa!": a broom sweeps the cloth, the word stamps down in gold, and the phone feels it. The settebello, re bello, napola and asso piglia tutto get their own moments too.
        • A new Game Center achievement, Tre Sette: hold three sevens in one hand.
        • The ranked card shows your points and how many more the next division needs.
        • The ranked road pays on the way up: denari at three stops inside every division, and a pack in your album at the top of it, once a season. Its message now comes once, after the game's result.
        • Tap a card twice to play it, even one you had already picked up.
        • New players choose between the coach and a plain table on their first visit.
        • One more turn of the wheel each day, for a short video, after the free one.
        • A new setting to hide the tag in the corner of the table that recaps each move.
        • At a table with friends, each sweep now plays the flourish its player chose, not only yours.
        • The no-ads purchase now shows its price in your own currency.
        • Ads stay away from your cards, the no-ads page and a pack being opened.
        • Fixes: a card no longer stays stuck in the air when a call interrupts a drag, quick taps no longer count a game twice or put a stake down twice, a tap that lands with the clock no longer plays two moves, and the shop scrolls more smoothly.
        """,

        "fr-FR": """
        Merci de jouer à Scopa Bella ! Une nouvelle région sur la route, et une table qui fête avec vous.

        • Le Piémont rejoint la campagne : six tables de Turin à la Mole Antonelliana, entre la Ligurie et Naples, et la marque de place Vin au bout. Toutes les étoiles que vous aviez gagnées sont gardées.
        • Une vraie « Scopa ! » : un balai traverse le tapis, le mot s'imprime en or, et le téléphone le sent. Le settebello, le re bello, la napola et l'asso piglia tutto ont aussi leur moment.
        • Un nouveau succès Game Center, Tre Sette : avoir trois sept en main.
        • La carte du classé montre vos points et combien il en faut encore pour la division suivante.
        • La route du classé paie en chemin : des deniers à trois étapes dans chaque division, et un paquet dans votre album au sommet, une fois par saison. Son message arrive maintenant une seule fois, après le résultat de la partie.
        • Touchez une carte deux fois pour la jouer, même si vous l'aviez déjà levée.
        • Les nouveaux joueurs choisissent entre le coach et une table nue dès leur première visite.
        • Un tour de roue de plus chaque jour, contre une courte vidéo, après le tour gratuit.
        • Un nouveau réglage pour masquer l'étiquette du coin de la table qui rappelle chaque coup.
        • À une table entre amis, chaque scopa joue désormais l'effet choisi par son joueur, pas seulement le vôtre.
        • L'achat sans pub affiche maintenant son prix dans votre devise.
        • Les pubs restent loin de vos cartes, de la page sans pub et d'un paquet qu'on ouvre.
        • Corrections : une carte ne reste plus suspendue quand un appel interrompt un glissement, les tapes rapides ne comptent plus une partie deux fois et ne misent plus deux fois, une tape qui tombe avec la fin du chrono ne joue plus deux coups, et la boutique défile plus en douceur.
        """,

        "it": """
        Grazie di giocare a Scopa Bella! Una nuova regione sulla strada, e un tavolo che festeggia con te.

        • Il Piemonte entra nella campagna: sei tavoli da Torino alla Mole Antonelliana, tra la Liguria e Napoli, e il segno Vino per il tuo posto alla fine. Tutte le stelle che avevi vinto restano tue.
        • Una vera «Scopa!»: una scopa attraversa il panno, la parola si stampa in oro, e il telefono la sente. Anche il settebello, il re bello, la napola e l'asso piglia tutto hanno il loro momento.
        • Un nuovo obiettivo Game Center, Tre Sette: tieni in mano tre sette insieme.
        • La carta della classificata mostra i tuoi punti e quanti ne servono ancora per la prossima divisione.
        • La strada della classificata paga lungo la salita: denari a tre tappe dentro ogni divisione, e un pacchetto nell'album in cima, una volta a stagione. Il suo messaggio ora arriva una volta sola, dopo il risultato della partita.
        • Tocca una carta due volte per giocarla, anche se l'avevi già alzata.
        • I nuovi giocatori scelgono tra il coach e un tavolo semplice alla prima visita.
        • Un giro di ruota in più ogni giorno, con un breve video, dopo quello gratis.
        • Una nuova impostazione per nascondere l'etichetta nell'angolo del tavolo che riassume ogni mossa.
        • A un tavolo con gli amici, ogni scopa ora mostra l'effetto scelto da chi la fa, non solo il tuo.
        • L'acquisto senza pubblicità ora mostra il prezzo nella tua valuta.
        • La pubblicità sta lontana dalle tue carte, dalla pagina senza pubblicità e da un pacchetto che si apre.
        • Correzioni: una carta non resta più sospesa quando una chiamata interrompe un trascinamento, i tocchi veloci non contano più una partita due volte e non puntano più due volte, un tocco che arriva con lo scadere del tempo non gioca più due mosse, e il negozio scorre più fluido.
        """,
    ],

    "1.2": [
        "en-US": """
        Thank you for playing Scopa Bella! This one brings Italy's regional rules to the table, and music to play them to.

        • House rules: play Scopone (four in two teams, ten cards each), Re bello, Napola and Asso piglia tutto. Mix them at any table with friends, or meet them one by one in the campaign, each with a short lesson the first time.
        • A rule in every region of the campaign: the Napola in Napoli, Asso piglia tutto in Sicily, Re bello in Venice and the Scopone in Rome. Liguria stays classic, and every stage says which rules it plays.
        • Six new songs for the table, from a slow Pomeriggio waltz to a Tarantella and the legendary Mergellina. Listen before you buy, in the shop's new Songs section.
        • The campaign has its own leaderboard, among everyone or just your friends, and the map shows who has reached each stage, friends first.
        • Ranked finds you an opponent faster and more reliably, and the screen before a game is simpler: two medals, and what a win or a loss is worth.
        • The wheel shows what everyone else won today, friends first.
        • A clearer shop, with a bar to jump between sections, a short guide to rarities and packs, and rarities named in your language.
        • Scopa without ads: a one-time purchase in Settings that removes the banner and the ads between games. The videos that pay denari stay, for whenever you want them.
        • Fewer notifications: one a day at most, when the wheel's free spin is back.
        • Also: questions like "Forget this game?" now appear in the middle of the screen on every device, and a pack marks the cards that are new in your album.
        """,

        "en-GB": """
        Thank you for playing Scopa Bella! This one brings Italy's regional rules to the table, and music to play them to.

        • House rules: play Scopone (four in two teams, ten cards each), Re bello, Napola and Asso piglia tutto. Mix them at any table with friends, or meet them one by one in the campaign, each with a short lesson the first time.
        • A rule in every region of the campaign: the Napola in Napoli, Asso piglia tutto in Sicily, Re bello in Venice and the Scopone in Rome. Liguria stays classic, and every stage says which rules it plays.
        • Six new songs for the table, from a slow Pomeriggio waltz to a Tarantella and the legendary Mergellina. Listen before you buy, in the shop's new Songs section.
        • The campaign has its own leaderboard, among everyone or just your friends, and the map shows who has reached each stage, friends first.
        • Ranked finds you an opponent faster and more reliably, and the screen before a game is simpler: two medals, and what a win or a loss is worth.
        • The wheel shows what everyone else won today, friends first.
        • A clearer shop, with a bar to jump between sections, a short guide to rarities and packs, and rarities named in your language.
        • Scopa without ads: a one-time purchase in Settings that removes the banner and the ads between games. The videos that pay denari stay, for whenever you want them.
        • Fewer notifications: one a day at most, when the wheel's free spin is back.
        • Also: questions like "Forget this game?" now appear in the centre of the screen on every device, and a pack marks the cards that are new in your album.
        """,

        "fr-FR": """
        Merci de jouer à Scopa Bella ! Cette version apporte à la table les règles des régions d'Italie, et la musique pour les jouer.

        • Règles maison : jouez au Scopone (à quatre en deux équipes, dix cartes chacun), au Re bello, à la Napola et à l'Asso piglia tutto. Mélangez-les à n'importe quelle table entre amis, ou découvrez-les une à une dans la campagne, chacune avec une courte leçon la première fois.
        • Une règle dans chaque région de la campagne : la Napola à Naples, l'Asso piglia tutto en Sicile, le Re bello à Venise et le Scopone à Rome. La Ligurie reste classique, et chaque étape dit quelles règles elle joue.
        • Six nouvelles chansons pour la table, de la lente valse Pomeriggio à la Tarantella et à la légendaire Mergellina. Écoutez-les avant d'acheter, dans le nouveau rayon Chansons de la boutique.
        • La campagne a son classement, avec tout le monde ou entre amis, et la carte montre qui a atteint chaque étape, vos amis en premier.
        • Le classé vous trouve un adversaire plus vite et plus sûrement, et l'écran avant une partie est plus simple : deux médailles, et ce que vaut une victoire ou une défaite.
        • La roue montre ce que les autres ont gagné aujourd'hui, vos amis en premier.
        • Une boutique plus claire, avec une barre pour passer d'un rayon à l'autre, un petit guide des raretés et des paquets, et des raretés nommées dans votre langue.
        • Scopa sans pub : un achat unique, dans les Réglages, qui retire la bannière et les pubs entre les parties. Les vidéos qui rapportent des deniers restent, pour quand vous en voulez.
        • Moins de notifications : une par jour au plus, quand le tour gratuit de la roue revient.
        • Et aussi : les questions comme « Abandonner cette partie ? » s'affichent au milieu de l'écran sur tous les appareils, et un paquet signale les cartes nouvelles dans votre album.
        """,

        "it": """
        Grazie di giocare a Scopa Bella! Questa versione porta al tavolo le regole delle regioni d'Italia, e la musica per giocarle.

        • Regole della casa: gioca a Scopone (in quattro in due squadre, dieci carte a testa), Re bello, Napola e Asso piglia tutto. Mescolale a qualsiasi tavolo con gli amici, o scoprile una alla volta nella campagna, ognuna con una breve lezione la prima volta.
        • Una regola in ogni regione della campagna: la Napola a Napoli, l'Asso piglia tutto in Sicilia, il Re bello a Venezia e lo Scopone a Roma. La Liguria resta classica, e ogni tappa dice con quali regole si gioca.
        • Sei nuove canzoni per il tavolo, dal lento valzer Pomeriggio alla Tarantella fino alla leggendaria Mergellina. Ascoltale prima di comprarle, nel nuovo reparto Canzoni del negozio.
        • La campagna ha la sua classifica, tra tutti o solo tra amici, e la mappa mostra chi è arrivato a ogni tappa, prima i tuoi amici.
        • La classificata ti trova un avversario più in fretta e in modo più affidabile, e la schermata prima di una partita è più semplice: due medaglie, e quanto vale una vittoria o una sconfitta.
        • La ruota mostra cosa hanno vinto gli altri oggi, prima i tuoi amici.
        • Un negozio più chiaro, con una barra per saltare da un reparto all'altro, una piccola guida a rarità e pacchetti, e le rarità nella tua lingua.
        • Scopa senza pubblicità: un acquisto unico, nelle Impostazioni, che toglie il banner e la pubblicità tra le partite. I video che pagano denari restano, per quando li vuoi tu.
        • Meno notifiche: al massimo una al giorno, quando torna il giro gratis della ruota.
        • E poi: domande come «Dimenticare questa partita?» compaiono al centro dello schermo su ogni dispositivo, e un pacchetto segnala le carte nuove nel tuo album.
        """,
    ],

    "1.1": [
        "en-US": """
        Thank you for playing Scopa Bella! This is a big one, and a gift is waiting for you in the game.

        • Campaign: a journey through Italy in 30 stages, from Liguria to Rome. Opponents get sharper as you go, every stage has three stars to win, and each region ends with a prize.
        • A new lobby with Ranked front and center: your league medal, your win rate and how far to the next division. Win medals to wear at your seat and app icons struck in metal.
        • A wheel to spin, free once a day: denari, card packs, shop items, and now and then the gran premio of 2,500 denari and a Forziere pack.
        • The album goes on in four volumes, Riviera, Napoli, Pergamena and Notturna, each with a prize of its own.
        • Redrawn table cloths (Campo, Lino, Maiolica, Ventaglio, Velluto), and a shop that tries them on a miniature table.
        • A thank-you gift for everyone: 2 Reliquia and 2 Forziere packs.
        • The season's ladder, among everyone or just your friends, with win rates. Before a ranked game, see who you face, what a win or a loss is worth, and your winning run. Nobody free? The house offers to play you while the search goes on.
        • Also: one-tap play, videos that pay 100 denari with no daily limit, a field for coupons and friend codes in the shop, and weekly tasks that show clearly when they're done.
        """,

        "en-GB": """
        Thank you for playing Scopa Bella! This is a big one, and a gift is waiting for you in the game.

        • Campaign: a journey through Italy in 30 stages, from Liguria to Rome. Opponents get sharper as you go, every stage has three stars to win, and each region ends with a prize.
        • A new lobby with Ranked front and centre: your league medal, your win rate and how far to the next division. Win medals to wear at your seat and app icons struck in metal.
        • A wheel to spin, free once a day: denari, card packs, shop items, and now and then the gran premio of 2,500 denari and a Forziere pack.
        • The album goes on in four volumes, Riviera, Napoli, Pergamena and Notturna, each with a prize of its own.
        • Redrawn table cloths (Campo, Lino, Maiolica, Ventaglio, Velluto), and a shop that tries them on a miniature table.
        • A thank-you gift for everyone: 2 Reliquia and 2 Forziere packs.
        • The season's ladder, among everyone or just your friends, with win rates. Before a ranked game, see who you face, what a win or a loss is worth, and your winning run. Nobody free? The house offers to play you while the search goes on.
        • Also: one-tap play, videos that pay 100 denari with no daily limit, a field for coupons and friend codes in the shop, and weekly tasks that show clearly when they're done.
        """,

        "fr-FR": """
        Merci de jouer à Scopa Bella ! Cette mise à jour est copieuse, et un cadeau vous attend dans le jeu.

        • Campagne : un voyage à travers l'Italie en 30 étapes, de la Ligurie à Rome. Des adversaires de plus en plus forts, trois étoiles à gagner à chaque étape, et un prix au bout de chaque région.
        • Un nouveau salon, avec le classé en vedette : votre médaille de ligue, votre taux de réussite et ce qu'il reste jusqu'à la division suivante. Gagnez des médailles à porter à votre place et des icônes d'app frappées dans le métal.
        • Une roue à faire tourner, gratuite chaque jour : des deniers, des paquets de cartes, des objets de la boutique et, de temps en temps, le gran premio de 2\u{202F}500 deniers avec un paquet Forziere.
        • L'album continue en quatre volumes, Riviera, Napoli, Pergamena et Notturna, chacun avec son propre prix.
        • Des tapis redessinés (Campo, Lino, Maiolica, Ventaglio, Velluto), et une boutique qui vous les montre sur une table miniature.
        • Un cadeau pour vous remercier : 2 paquets Reliquia et 2 paquets Forziere.
        • Le classement de la saison, avec tout le monde ou entre amis, et le taux de réussite de chacun. Avant une partie classée : votre adversaire, ce que rapporte une victoire ou coûte une défaite, et votre série en cours. Personne de libre ? La maison vous propose une partie pendant que la recherche continue.
        • Et aussi : jouer d'un seul toucher, des vidéos qui rapportent 100 deniers sans limite quotidienne, un champ pour les coupons et codes d'amis dans la boutique, et des tâches de la semaine qui indiquent clairement quand elles sont terminées.
        """,

        "it": """
        Grazie di giocare a Scopa Bella! Questo aggiornamento è ricco, e nel gioco ti aspetta un regalo.

        • Campagna: un viaggio attraverso l'Italia in 30 tappe, dalla Liguria a Roma. Avversari sempre più forti, tre stelle da vincere a ogni tappa e un premio alla fine di ogni regione.
        • Una nuova sala con la classificata in primo piano: la tua medaglia di lega, la tua percentuale di vittorie e quanto manca alla prossima divisione. Vinci medaglie da portare al tuo posto e icone dell'app coniate nel metallo.
        • Una ruota da girare, gratis ogni giorno: denari, pacchetti di carte, oggetti del negozio e, ogni tanto, il gran premio di 2.500 denari con un pacchetto Forziere.
        • L'album continua in quattro volumi, Riviera, Napoli, Pergamena e Notturna, ognuno con il suo premio.
        • Panni ridisegnati (Campo, Lino, Maiolica, Ventaglio, Velluto) e un negozio che te li mostra su un tavolo in miniatura.
        • Un regalo per ringraziarti: 2 pacchetti Reliquia e 2 pacchetti Forziere.
        • La classifica della stagione, tra tutti o solo tra amici, con la percentuale di vittorie di ognuno. Prima di una partita classificata: chi affronti, quanto vale una vittoria o una sconfitta, e la tua serie di vittorie. Nessuno libero? La casa ti propone una partita mentre la ricerca continua.
        • E poi: gioco con un tocco, video che danno 100 denari senza limite giornaliero, un campo per coupon e codici amico nel negozio, e compiti della settimana che mostrano chiaramente quando sono fatti.
        """,
    ],
]
