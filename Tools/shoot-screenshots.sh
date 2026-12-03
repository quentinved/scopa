#!/bin/sh
# Takes the App Store screenshots by driving a simulator through the launch flags in
# Scopa/Game/DebugLaunch.swift, so a shot is a real frame of the real app rather than a
# mockup. Debug build only: the flags are compiled out of Release.
#
#   Tools/shoot-screenshots.sh <Scopa.app> "<simulator name>" <output directory> [languages]
#
# Apple wants one 6.9" iPhone set and, because the app runs on iPad, one 13" iPad set. The
# languages default to the six the app speaks, and each one lands in its own subdirectory
# named for the App Store locale it belongs to. en-GB, en-AU, en-CA, fr-CA and es-MX are
# not shot: Tools/frame-screenshots.sh frames them from en-US, fr-FR and es-ES.
set -e
app=$1
device=$2
out=$3
languages=${4:-"en-US fr-FR it es-ES de-DE pt-BR"}
bundle=com.quentinvedrenne.scopa
[ -n "$app" ] && [ -n "$device" ] && [ -n "$out" ] || {
    echo "usage: shoot-screenshots.sh <Scopa.app> <simulator name> <output directory>" >&2
    exit 2
}
mkdir -p "$out"

# Terminating an app that is not running can hang indefinitely on a freshly erased device.
# Nothing downstream cares whether it worked, so it is given ten seconds and then cut loose.
terminate_quietly() {
    xcrun simctl terminate "$device" "$bundle" >/dev/null 2>&1 &
    pid=$!
    waited=0
    while kill -0 "$pid" 2>/dev/null && [ "$waited" -lt 10 ]; do
        sleep 1
        waited=$((waited + 1))
    done
    kill -9 "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
}

# Matched on the device's name, so a UDID works as well as "iPad Pro 13-inch (M5)".
# The shop sheet carries the banner on both devices since 1.3, so neither may show the
# stand-in strip in a store shot.
shopAds=-noAds

# Erased first: a tracking prompt left unanswered by an earlier launch stays queued on
# the device and will sit in front of every shot, however the app is launched.
if [ -z "${SCOPA_KEEP_DEVICE:-}" ]; then
    xcrun simctl shutdown "$device" >/dev/null 2>&1 || true
    xcrun simctl erase "$device"
    xcrun simctl boot "$device" >/dev/null 2>&1 || true
fi
xcrun simctl bootstatus "$device" -b >/dev/null
xcrun simctl install "$device" "$app"

# A name already chosen and the walkthrough already seen, so no first-launch sheet stands
# in front of a shot.
xcrun simctl spawn "$device" defaults write "$bundle" playerName -string Quentin
xcrun simctl spawn "$device" defaults write "$bundle" hasSeenRules -bool true
# The daily nudge already answered: the deals planted below would otherwise have it asked.
xcrun simctl spawn "$device" defaults write "$bundle" reminders.offered -bool true

# A few days of the daily deal already played. A phone that has never played one gives
# the deal the whole width with the week's card under it, and the doors fall off the
# bottom of the lobby.
support="$(xcrun simctl get_app_container "$device" "$bundle" data)/Library/Application Support"
mkdir -p "$support"
played() {
    printf '{"day":"%s","mine":%s,"playedAt":"%sT20:30:00Z","scope":%s,"theirs":%s}' \
        "$(date -v-"$1"d +%Y-%m-%d)" "$2" "$(date -v-"$1"d +%Y-%m-%d)" "$3" "$4"
}
printf '{"results":[%s,%s,%s],"version":1}\n' \
    "$(played 3 8 1 3)" "$(played 2 6 0 5)" "$(played 1 9 2 2)" > "$support/daily.json"

# The status bar Apple's own screenshots use.
xcrun simctl status_bar "$device" override \
    --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3

# One launch to warm up: the first after an erase is slow enough that a shot timed for a
# warm app catches the lobby, a card still in the air, or a blank white frame.
xcrun simctl launch "$device" "$bundle" -noGameCenter -noAds >/dev/null
sleep 15

shot() {
    name=$1
    wait_for=$2
    shift 2
    # SCOPA_ONLY="1-table 5-lobby" retakes just those, for a frame that came out wrong.
    case " ${SCOPA_ONLY:-$name} " in *" $name "*) ;; *) return 0 ;; esac
    mkdir -p "$out/$locale"
    terminate_quietly
    # -noGameCenter keeps Apple's sign-in sheet off every shot, and the ad flags skip the
    # consent form and the tracking prompt. -AppleLanguages and -AppleLocale are read from
    # the launch arguments, so one install can be shot in every language. -hour 12 holds
    # every shot in plain daylight, so a frame retaken in the evening matches the rest.
    xcrun simctl launch "$device" "$bundle" \
        -AppleLanguages "($language)" -AppleLocale "$region" \
        -noGameCenter -hour 12 "$@" >/dev/null
    sleep "$wait_for"
    xcrun simctl io "$device" screenshot --type=png "$out/$locale/$name.png" >/dev/null 2>&1
    echo "  $locale/$name.png"
}

for locale in $languages; do
    # The App Store locale and the language the app is launched in are not spelled the same.
    case "$locale" in
        en-US) language=en; region=en_US ;;
        fr-FR) language=fr; region=fr_FR ;;
        it)    language=it; region=it_IT ;;
        es-ES) language=es; region=es_ES ;;
        de-DE) language=de; region=de_DE ;;
        pt-BR) language=pt-BR; region=pt_BR ;;
        *)     language=${locale%%-*}; region=$(echo "$locale" | tr - _) ;;
    esac

    # Numbered in the order they were first shot; the product page's order is set by the
    # frames in Tools/ScreenshotFramer/captions.swift. $rank plants a league on the chair:
    # a rating belongs to a real account, and a fresh simulator has none.
    rank="-rank 1480 -rankGames 42"
    # Part way down the road and through the album. The album is kept in the defaults, so
    # every shot with the lobby in it is given the same one rather than whatever the shot
    # before left behind. Merletto, the ninth volume, so the page is one of the new decks
    # and the tenth still waits locked on the shelf.
    road="-campaignStage 8"
    album="-volume merletto -collected 26 -packs 1"
    # Ten seconds: at seven the deal is not finished and the shot is of the lobby. Check
    # what landed, and shoot it again if the bot swept first and left a bare cloth.
    # -assist normal: the coach turned on by 2-coach outlives the launch, and would
    # otherwise make the next language's table shot a copy of its coach shot.
    shot 1-table   13 -noAds -quickGame -selectFirst -assist normal
    # Long enough for the bot to have played and the coach to be explaining your
    # card rather than saying the bot is thinking. At fourteen a loaded Mac still caught
    # Hugo with his card in his hand.
    shot 2-coach   17 -noAds -coach -selectFirst
    # Sixteen seconds: three bots deal themselves in one after another, and under about
    # fifteen a card is still in the air over the cloth.
    shot 3-teams   16 -noAds -startTable -seats 4 -teams -bots 3 -selectFirst
    shot 4-ranked  10 -noAds -online $rank -denari 2000 $album
    # The shop's 2000 denari outlive it too, so the lobby is given them up front rather
    # than showing an empty purse in the first language and a full one in the rest.
    # $road walks the campaign part way, for the door that leads to it. The quick games
    # shot above leave one saved, which would turn the quick door into a resume door.
    shot 5-lobby   11 -noAds $rank -denari 2000 $road $album -savedGame none
    # Opened on the cloths, the shelf that changes the whole table. No ads on either
    # device: the sheet carries the banner, and a stand-in strip has no place in the store.
    shot 6-shop    16 $shopAds -shop -shelf tapis -denari 2000 $album
    shot 7-rules   13 -noAds -rules
    # Every way to play people you know: the store's "play with friends" frame.
    shot 8-friends 12 -noAds $rank -denari 2000 $album -friends
    # The map is a cover put up a beat after launch, and the road draws itself in; give
    # it time to stop moving.
    shot 9-campaign 14 -noAds $road -campaign
    # Before the turn, so the gran premio sits at the top where the pointer is.
    shot 10-wheel  12 -noAds $rank -denari 2000 $album -wheelReset -wheel
    # Eight volumes full and the ninth under way, so the shelf of books along the top shows
    # gold, a page part filled, and the last one still locked.
    # Scrolled down to the cards themselves, so the page shows the new volume's drawing,
    # and further on than the lobby's album so the page is mostly full, a few gaps to go.
    shot 11-album  15 -noAds $rank -denari 2000 -volume merletto -collected 36 -packs 1 -album -albumEnd
done

terminate_quietly
echo "$out"
