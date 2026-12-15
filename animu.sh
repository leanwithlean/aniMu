#!/bin/sh
# HELP: Stream anime using AniMu (ani-cli)
# ICON: animu

. /opt/muos/script/var/func.sh

if [ -d "/mnt/sdcard/ports/animu" ]; then
    PORT_DIR="/mnt/sdcard/ports/animu"
elif [ -d "/mnt/mmc/ports/animu" ]; then
    PORT_DIR="/mnt/mmc/ports/animu"
elif [ -d "/mnt/sdcard/ports/ani-cli" ]; then
    PORT_DIR="/mnt/sdcard/ports/ani-cli"
elif [ -d "/mnt/mmc/ports/ani-cli" ]; then
    PORT_DIR="/mnt/mmc/ports/ani-cli"
else
    PORT_DIR="/ports/animu"
fi

# Resolve the real system mpv binary BEFORE prepending /tmp/animu_bin to PATH
REAL_MPV=$(command -v mpv || echo "/usr/bin/mpv")

mkdir -p /tmp/animu_bin
trap 'rm -rf /tmp/animu_bin' EXIT

export PATH="/tmp/animu_bin:$PORT_DIR:/usr/bin:/bin:/usr/local/bin:/opt/muos/bin:$PATH"
export HOME="/root"
export ANI_CLI_HIST_DIR="$PORT_DIR"

# 1. Anti-glitch settings for the 640x480 handheld screen + On-Screen HUD
export ANI_CLI_MENU_FLAGS="--no-unicode --height=12"
export ANI_CLI_PLAYER_FLAGS="--fs --vo=sdl --really-quiet --osd-level=1 --osd-bar"

# 2. Copy binaries to tmpfs so +x permissions work on exFAT/FAT32 SD cards
tr -d '\r' < "$PORT_DIR/ani-cli" > /tmp/animu_bin/ani-cli
cp -f "$PORT_DIR/fzf" /tmp/animu_bin/fzf
chmod +x /tmp/animu_bin/ani-cli /tmp/animu_bin/fzf

# 3. Create a loop-safe mpv wrapper that wipes video pixels and forces terminal repaint
cat << EOF > /tmp/animu_bin/mpv
#!/bin/sh
if [ "\$0" = "$REAL_MPV" ]; then
    exit 1
fi
"$REAL_MPV" "\$@"
dd if=/dev/zero of=/dev/fb0 bs=1228800 count=2 2>/dev/null
killall -WINCH muterm 2>/dev/null
tput reset
printf "\033[2J\033[H"
EOF
chmod +x /tmp/animu_bin/mpv

# 4. Strict input configuration ensuring B / Backspace only quits
mkdir -p /root/.config/mpv
cat << 'EOF' > /root/.config/mpv/input.conf
ESC quit
q quit
BS quit
y show-progress
Y show-progress
ENTER cycle pause
SPACE cycle pause
RIGHT seek 10
LEFT seek -10
EOF

# 5. Helper function to centre normal-sized text on any terminal width
print_center() {
    COLS=$(tput cols 2>/dev/null || echo 50)
    TEXT="$1"
    PAD=$(( (COLS - ${#TEXT}) / 2 ))
    [ "$PAD" -lt 0 ] && PAD=0
    printf "%${PAD}s%s\n" "" "$2"
}

# 6. Built-in updater function
update_animu() {
    echo ""
    printf "\033[1;33mChecking GitHub for updates...\033[0m\n"
    curl -sSLk --resolve raw.githubusercontent.com:443:185.199.108.133 -A "Mozilla/5.0" \
        "https://raw.githubusercontent.com/pystardust/ani-cli/master/ani-cli" -o "$PORT_DIR/ani-cli.new"

    if [ -s "$PORT_DIR/ani-cli.new" ] && grep -q "version_number=" "$PORT_DIR/ani-cli.new"; then
        CUR_VER=$(grep -m 1 'version_number=' "$PORT_DIR/ani-cli" | cut -d'"' -f2 | tr -d ' ')
        NEW_VER=$(grep -m 1 'version_number=' "$PORT_DIR/ani-cli.new" | cut -d'"' -f2 | tr -d ' ')

        if cmp -s "$PORT_DIR/ani-cli" "$PORT_DIR/ani-cli.new"; then
            rm -f "$PORT_DIR/ani-cli.new"
            printf "\033[1;36mAlready up to date (version %s).\033[0m\n" "$CUR_VER"
        else
            mv "$PORT_DIR/ani-cli.new" "$PORT_DIR/ani-cli"
            tr -d '\r' < "$PORT_DIR/ani-cli" > /tmp/animu_bin/ani-cli
            chmod +x /tmp/animu_bin/ani-cli
            printf "\033[1;32mUpdated from %s to %s!\033[0m\n" "$CUR_VER" "$NEW_VER"
        fi
    else
        rm -f "$PORT_DIR/ani-cli.new"
        printf "\033[1;31mUpdate failed: Could not reach GitHub.\033[0m\n"
    fi
    sleep 2
}

# 7. Main loop
ESC=$(printf '\033')
GRY="${ESC}[0;90m"
CYN="${ESC}[1;36m"
WHT="${ESC}[1;37m"
RST="${ESC}[0m"

while true; do
    clear
    print_center ".----------------------." "${GRY}.----------------------.${RST}"
    print_center "|  >>  A N I M U  v1   |" "${GRY}|${RST}  ${CYN}>>${RST}  ${WHT}A N I M U${RST}  ${CYN}v1${RST}   ${GRY}|${RST}"
    print_center "'----------------------'" "${GRY}'----------------------'${RST}"
    echo ""

    /tmp/animu_bin/ani-cli -q 1080p --no-detach
    echo ""
    printf "[ENTER] Search again  |  [u] Update AniMu  |  [q] Quit: "
    read -r CHOICE
    case "$CHOICE" in
        u|U|update) update_animu ;;
        q|Q|exit) break ;;
    esac
done