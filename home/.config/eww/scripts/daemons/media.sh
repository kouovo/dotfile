#!/usr/bin/env bash
# Feeds (deflisten media-json) in globals.yuck: prints one JSON object per
# player metadata change with the fields player_name, volume, status, artist,
# title, position, length, length_seconds, url, progress (0-100) and art (path
# to a square cover image, or "").
# Requires: wget, playerctl, jq, magick
# playerctl bugs that affect this script:
# - Wrong position sometimes due to https://github.com/altdesktop/playerctl/issues/58
# - Wrong position sometimes due to https://github.com/altdesktop/playerctl/issues/102
# - Firefox position retrieved through playerctl is often wrong, especially
#   after seeking / skipping. It could be because Firefox is re-using the same
#   player instance even if playing different media in different tabs.
#   https://github.com/altdesktop/playerctl/issues/289
# - If using mpv + yt-dlp, and a video is loading, position starts moving before
#   the video has started playing

eww_media_dir=/tmp/eww-media
mkdir -p "$eww_media_dir"
art=$eww_media_dir/art

last_art_url="-1"
last_art=""

duration_to_seconds() {
    local colons="${1//[^:]}"
    local tokens hours minutes seconds
    tokens="$(tr ':' ' ' <<<"$1")"
    # It can only be 0, 1 or 2
    case "${#colons}" in
        2) read -r hours minutes seconds <<<"$tokens" ;;
        1) hours=0; read -r minutes seconds <<<"$tokens" ;;
        *) hours=0; minutes=0; seconds=0 ;;
    esac
    echo $((10#$hours * 3600 + 10#$minutes * 60 + 10#$seconds))
}

# Crops the biggest centered square from $1 into $art.
publish_art() {
    magick "$1" -gravity Center -extent 1:1 "$1"
    cp "$1" "$art"
}

# Prints the path of the cover image for art URL $1, or "" if there is none.
resolve_art() {
    local art_url="$1" art_path
    if [[ -z "$art_url" ]]; then
        return
    fi

    # Chromium flatpak stores files in a different directory
    if [[ "$art_url" =~ ^file:///tmp/.org.chromium.Chromium ]]; then
        art_path="$(sed 's@file://@'"$XDG_RUNTIME_DIR"'/.flatpak/org.chromium.Chromium@' <<<"$art_url")"
        publish_art "$art_path" && echo "$art"
    elif [[ "$art_url" =~ ^file:/// ]]; then
        publish_art "${art_url#file://}" && echo "$art"
    else
        # Cache downloads by URL.
        # Note: curl occasionally fails to download thumbnails from ytimg.com.
        art_path=$eww_media_dir/"$(base64 -w 0 <<<"$art_url" | tr '/' '_')"
        if [[ -f "$art_path" ]]; then
            cp "$art_path" "$art" && echo "$art"
        elif wget --quiet "$art_url" -O "$art_path"; then
            publish_art "$art_path" && echo "$art"
        fi
    fi
}

# Get info in this weird format
# - @@property@@value@@property@@ is highly unlikely to be used inside artist or
#   title names
# - JSON format would be tricky with quotes that need to be escaped
playerctl --follow metadata --format '@@playerName@@{{playerName}}@@playerName@@ @@volume@@{{volume * 100}}@@volume@@ @@status@@{{lc(status)}}@@status@@ @@position@@{{duration(position)}}@@position@@ @@length@@{{duration(mpris:length)}}@@length@@ @@artUrl@@{{mpris:artUrl}}@@artUrl@@ @@artist@@{{artist}}@@artist@@ @@title@@{{title}}@@title@@ @@url@@{{url}}@@url@@' | while read -r line; do
    field() { sed "s/.*@@$1@@\(.*\)@@$1@@.*/\1/" <<<"$line"; }
    player_name="$(field playerName)"
    volume="$(field volume)"
    status="$(field status)"
    url="$(field url)"
    position="$(field position)"
    length="$(field length)"
    art_url="$(field artUrl)"
    artist="$(field artist)"
    title="$(field title)"

    [[ -n "$artist" ]] || artist="N/A"
    [[ -n "$title" ]] || title="N/A"

    if [[ "$title" == "ytsearch:'"* ]]; then
        # Remove ^ytsearch:' and the final quote
        title=${title:10:-1}
    fi

    if [[ "$artist" == *" - Topic" ]]; then
        artist=${artist::-8}
    fi

    position_seconds="$(duration_to_seconds "$position")"
    length_seconds="$(duration_to_seconds "$length")"
    ((length_seconds > 0)) || length_seconds=1
    progress=$((position_seconds * 100 / length_seconds))
    ((progress <= 100)) || progress=100

    # Do not re-process the cover on every position update.
    if [[ "$art_url" != "$last_art_url" ]]; then
        last_art="$(resolve_art "$art_url")"
        last_art_url=$art_url
    fi

    jq -nc \
        --arg player_name "$player_name" \
        --arg volume "$volume" \
        --arg status "$status" \
        --arg artist "$artist" \
        --arg title "$title" \
        --arg position "$position" \
        --arg length "$length" \
        --arg length_seconds "$length_seconds" \
        --arg url "$url" \
        --arg progress "$progress" \
        --arg art "$last_art" \
        '$ARGS.named'
done
