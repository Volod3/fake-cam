#!/usr/bin/env bash

INPUT="$1"
BASS="${2:-14}"          # бас у мікрофон, dB (10-20 нормально)
VOL="${3:-2}"            # загальна гучність мікрофона (множник)
LOCAL_VOL="${4:-30}"     # гучність у навушниках, %; 0 = не чути
LOCAL_BASS="${5:-14}"    # бас у навушниках, dB
FIFO="/tmp/fakemic.fifo"
LOG="/tmp/fake-cam.log"
TEMP_FILE=""
PIDS=()
KEEP_PID=""
PREV_SOURCE=""

stop_stream() {
  for p in "${PIDS[@]}"; do
    kill "$p" 2>/dev/null
  done
  sleep 0.3
  for p in "${PIDS[@]}"; do
    kill -9 "$p" 2>/dev/null
    wait "$p" 2>/dev/null
  done
  pkill -f "v4l2 /dev/video10" 2>/dev/null
  PIDS=()
}

stop_keepalive() {
  [ -n "$KEEP_PID" ] && kill "$KEEP_PID" 2>/dev/null
  pkill -f "parec.*FakeMic" 2>/dev/null
  KEEP_PID=""
}

unload_legacy() {
  pactl list short modules | grep -E "module-loopback.*FakeSink|module-remap-source|module-null-sink.*FakeSink" | awk '{print $1}' | xargs -r -n1 pactl unload-module 2>/dev/null
}

if [ "$INPUT" = "--off" ]; then
  stop_stream
  stop_keepalive
  unload_legacy
  pactl list short modules | grep -E "module-pipe-source.*FakeMic" | awk '{print $1}' | xargs -r -n1 pactl unload-module 2>/dev/null
  rm -f "$FIFO"
  sudo modprobe -r v4l2loopback 2>/dev/null
  echo "✅ Віртуальна камера і мікрофон видалені."
  exit 0
fi

if [ -z "$INPUT" ]; then
  echo "❌ Напиши так: ~/fake-cam.sh 'лінк_або_файл' [бас_мік] [гучність_мік] [навушники_%] [бас_навушники]"
  echo "   Прибрати все: ~/fake-cam.sh --off"
  exit 1
fi

cleanup() {
  trap - EXIT SIGINT SIGTERM
  echo -e "\n🛑 Зупиняю відео..."
  stop_stream
  stop_keepalive
  [ -n "$PREV_SOURCE" ] && pactl set-default-source "$PREV_SOURCE" 2>/dev/null
  [ -n "$TEMP_FILE" ] && rm -f "$TEMP_FILE"
  echo "✅ Готово. (FakeMic і камера лишаються. Прибрати все: ~/fake-cam.sh --off)"
  exit 0
}
trap cleanup EXIT SIGINT SIGTERM

# --- Відео ---
if [[ "$INPUT" =~ ^https?:// ]]; then
  echo "📥 Завантажую відео..."
  TEMP_FILE=$(mktemp /tmp/tiktok_XXXXXX.mp4)
  if ! yt-dlp --force-overwrites -f "best[format_id!*=download][ext=mp4]/best" -o "$TEMP_FILE" "$INPUT"; then
    echo "❌ Не вдалося скачати відео. Перевір посилання."
    exit 1
  fi
  VIDEO="$TEMP_FILE"
else
  VIDEO="$INPUT"
fi

if [ ! -f "$VIDEO" ]; then
  echo "❌ Файл не знайдено: $VIDEO"
  exit 1
fi

HAS_AUDIO=0
if ffprobe -v error -select_streams a -show_entries stream=index -of csv=p=0 "$VIDEO" 2>/dev/null | grep -q .; then
  HAS_AUDIO=1
fi

# --- Камера ---
if [ ! -e /dev/video10 ]; then
  sudo modprobe v4l2loopback video_nr=10 exclusive_caps=1 card_label="Fake Cam" max_buffers=2 || {
    echo "❌ Не вдалося завантажити v4l2loopback."
    exit 1
  }
fi

# --- Мікрофон ---
unload_legacy
if ! pactl list short modules | grep -q "module-pipe-source.*FakeMic"; then
  rm -f "$FIFO"
  pactl load-module module-pipe-source source_name=FakeMic file="$FIFO" \
    format=s16le rate=48000 channels=2 \
    source_properties=device.description=FakeMic >/dev/null || {
    echo "❌ Не вдалося створити FakeMic."
    exit 1
  }
  sleep 0.5
fi
pactl set-source-mute FakeMic 0
pactl set-source-volume FakeMic 100%

PREV_SOURCE=$(pactl get-default-source)
[ "$PREV_SOURCE" != "FakeMic" ] || PREV_SOURCE=""
pactl set-default-source FakeMic 2>/dev/null

# Не даємо FakeMic заснути
stop_keepalive
parec --device=FakeMic --format=s16le --rate=48000 --channels=2 --latency-msec=100 >/dev/null 2>&1 &
KEEP_PID=$!

MY_HEADPHONES=$(pactl get-default-sink)
echo "🎧 Твій вихід: $MY_HEADPHONES"
LOCAL_F=$(awk "BEGIN{print $LOCAL_VOL/100}")

# Ланцюжок: оригінал + виділені низи (підсилені й м'яко насичені)
# $1 = бас dB, $2 = гучність
afx() {
  echo "[0:a]aresample=48000,aformat=channel_layouts=stereo,bass=g=${1}:f=100:w=0.7,volume=${2},asoftclip=type=hard,volume=${3}[a]"
}

start_video() {
  stop_stream
  : > "$LOG"

  VFS="hflip,scale=1280:720:force_original_aspect_ratio=decrease,pad=1280:720:(ow-iw)/2:(oh-ih)/2,fps=30,format=yuv420p"

  # 1) Відео окремо
  if [ "$HAS_AUDIO" = 1 ]; then
    ffmpeg -y -nostdin -re -stream_loop -1 -i "$VIDEO" -an -vf "$VFS" -f v4l2 /dev/video10 \
      -loglevel warning >>"$LOG" 2>&1 &
  else
    echo "⚠️ У відео немає звуку — іде тільки картинка."
    ffmpeg -y -nostdin -re -stream_loop -1 -i "$VIDEO" -an -vf "$VFS" -f v4l2 /dev/video10 \
      -loglevel warning >>"$LOG" 2>&1 &
  fi
  PIDS+=($!)

  if [ "$HAS_AUDIO" = 1 ]; then
    # 2) Звук у мікрофон окремо
    ffmpeg -y -nostdin -re -stream_loop -1 -i "$VIDEO" -vn \
      -filter_complex "$(afx "$BASS" "$VOL" 1)" -map "[a]" \
      -f s16le -ar 48000 -ac 2 "$FIFO" \
      -loglevel warning >>"$LOG" 2>&1 &
    PIDS+=($!)

    # 3) Звук у навушники окремо
    if [ "$LOCAL_VOL" != "0" ]; then
      ffmpeg -y -nostdin -re -stream_loop -1 -i "$VIDEO" -vn \
        -filter_complex "$(afx "$LOCAL_BASS" "$VOL" "$LOCAL_F")" -map "[a]" \
        -f pulse -stream_name "Для_тебе" "$MY_HEADPHONES" \
        -loglevel warning >>"$LOG" 2>&1 &
      PIDS+=($!)
    fi
  fi

  sleep 1.5
  for p in "${PIDS[@]}"; do
    if ! kill -0 "$p" 2>/dev/null; then
      echo "❌ Один з процесів ffmpeg упав. Лог ($LOG):"
      tail -n 15 "$LOG"
      return 1
    fi
  done
  return 0
}

echo "▶️ Ефір: мік бас +${BASS}dB x${VOL} | навушники ${LOCAL_VOL}% бас +${LOCAL_BASS}dB"
start_video

while true; do
  echo ""
  echo "[1] 🔄 Перезапустити відео з 0:00   [0] 🛑 Зупинити"
  read -rp "Твій вибір: " act
  case "$act" in
    1) start_video && echo "🔄 Перезапущено!" ;;
    0) exit 0 ;;
  esac
done
