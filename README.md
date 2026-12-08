<p align="center">
  <img src="assets/banner.svg" alt="fakecam" width="100%">
</p>

<p align="center">
  <img alt="License" src="https://img.shields.io/badge/license-MIT-7aa2ff?style=for-the-badge">
  <img alt="Platform" src="https://img.shields.io/badge/platform-Linux-c77dff?style=for-the-badge&logo=linux&logoColor=white">
  <img alt="Audio" src="https://img.shields.io/badge/audio-PipeWire%20%7C%20PulseAudio-4c9aff?style=for-the-badge">
  <img alt="Shell" src="https://img.shields.io/badge/shell-bash-5fd38d?style=for-the-badge&logo=gnubash&logoColor=white">
</p>

<p align="center">
  <b>Відео з TikTok, YouTube чи файлу як віртуальна камера й мікрофон.</b><br>
  Працює в Telegram, Discord, Zoom, Meet, OBS і браузерах.<br>
  <sub>English: turns any video into a virtual webcam + microphone on Linux, with bass boost and local monitoring.</sub>
</p>

---

## ⚡ Встановлення

Одна команда:

```bash
curl -fsSL https://raw.githubusercontent.com/Volod3/fake-cam/main/install.sh | bash
```

<details>
<summary>Через wget або git</summary>

```bash
wget -qO- https://raw.githubusercontent.com/Volod3/fake-cam/main/install.sh | bash
```

```bash
git clone https://github.com/Volod3/fake-cam.git && cd fake-cam && ./install.sh
```
</details>

Скрипт ставить `fakecam` у `~/.local/bin` без sudo й одразу перевіряє систему.

| Дія | Команда |
|---|---|
| Оновити | `fakecam --update` |
| Перевірити систему | `fakecam --doctor` |
| Прибрати камеру й мікрофон | `fakecam --off` |
| Видалити утиліту | `curl -fsSL https://raw.githubusercontent.com/Volod3/fake-cam/main/install.sh \| bash -s -- --uninstall` |

### Залежності

Потрібні `ffmpeg`, `pactl` + `parec`, `v4l2loopback`, а для лінків ще й `yt-dlp`. Встанови одним рядком для свого дистрибутива:

<details open>
<summary><b>Arch / Manjaro / EndeavourOS</b></summary>

```bash
sudo pacman -S ffmpeg libpulse yt-dlp v4l2loopback-dkms linux-headers
```
</details>

<details>
<summary><b>Debian / Ubuntu / Mint</b></summary>

```bash
sudo apt install ffmpeg pulseaudio-utils yt-dlp v4l2loopback-dkms
```
</details>

<details>
<summary><b>Fedora</b> (потрібен RPM Fusion)</summary>

```bash
sudo dnf install ffmpeg pulseaudio-utils yt-dlp akmod-v4l2loopback
```
</details>

<details>
<summary><b>openSUSE</b></summary>

```bash
sudo zypper install ffmpeg pulseaudio-utils yt-dlp v4l2loopback-kmp-default
```
</details>

## 🚀 Швидкий старт

```bash
fakecam "https://vt.tiktok.com/ZSsonJTXX/" 10 8 30 10
```

```text
✔ Камера: /dev/video10 (Fake Cam)
✔ Мікрофон: FakeMic
▶ Ефір: бас +10dB, підсилення x8 | навушники 30% (бас +10dB)
  У дзвінку обери камеру "Fake Cam" і мікрофон "FakeMic".
[r] з початку   [q] вихід  >
```

Далі у Telegram/Discord/Zoom обери:

| | |
|---|---|
| 📷 Камера | **Fake Cam** |
| 🎤 Мікрофон | **FakeMic** (не «За замовчуванням») |
| ⚙️ Налаштування дзвінків | вимкни шумозаглушення й авторегулювання мікрофона, вони ріжуть музику |

Керування: **`r`** перезапуск з початку, **`q`** вихід.

## 🎛 Параметри

```text
fakecam <лінк|файл> [опції]
fakecam <лінк|файл> [бас] [підсилення] [навушники_%] [бас_навушників]
```

| Опція | Що робить | За замовч. |
|---|---|---|
| `-b, --bass N` | бас у мікрофон, dB | `10` |
| `-g, --gain N` | підсилення звуку: `1` без змін, більше означає жорсткіше зрізання (як повзунок >100% у Plasma) | `8` |
| `-l, --local N` | гучність у твоїх навушниках, % (`0` вимкнено) | `30` |
| `-L, --local-bass N` | бас у навушниках, dB | `10` |
| `--no-local` | не грати звук у навушники | |
| `--no-flip` | не віддзеркалювати картинку | |
| `-r, --res WxH` | роздільність камери | `1280x720` |
| `--fps N` | кадри за секунду | `30` |
| `--refresh` | перекачати відео, ігноруючи кеш | |
| `--setup` | зробити камеру постійною після перезавантаження | |
| `--update` | оновити fakecam | |
| `--doctor` | перевірити систему | |
| `--off` | прибрати віртуальні камеру й мікрофон | |

### Приклади

```bash
fakecam video.mp4                            # локальний файл
fakecam "https://youtu.be/..." -g 1.5 -b 0   # м'яко, як 150% у Plasma
fakecam "https://..." -g 12 -b 15            # жорстко
fakecam "https://..." --no-local             # без звуку в навушниках
```

## 🧠 Як це працює

```text
відео ──ffmpeg──► /dev/videoN                      (v4l2loopback → "Fake Cam")
      ──ffmpeg──► FIFO ► module-pipe-source        (→ "FakeMic")
      ──ffmpeg──► твої навушники                    (окремий потік)
```

- Мікрофон створюється через `module-pipe-source`, тому **вихідний пристрій емулювати не потрібно**: у списках лише `FakeMic`.
- Фонова `parec`-сесія не дає мікрофону «заснути» і обірвати звук.
- Відео, мікрофон і навушники це три незалежні процеси ffmpeg, затримка в одному не зупиняє інші.
- Мікрофон за замовчуванням на час роботи стає FakeMic і повертається назад при виході.
- Скачані відео кешуються в `~/.cache/fakecam`, повторний запуск миттєвий.

## 🩺 Проблеми

<details>
<summary>Камера не з'являється в застосунку</summary>

Закрий і відкрий застосунок після запуску `fakecam`. Для Flatpak/Snap може знадобитися дозвіл на доступ до `/dev/video*`.
</details>

<details>
<summary><code>v4l2loopback</code> не знайдено або не завантажується</summary>

Встанови пакет із розділу «Залежності». Після оновлення ядра без DKMS модуль треба перезібрати. Якщо він уже завантажений з іншими параметрами, виконай `fakecam --off`.
</details>

<details>
<summary>Звук хрипить</summary>

Зменш `--gain` до `2-4`. Це зрізання, воно так і працює.
</details>

<details>
<summary>Звук обривається через секунду</summary>

Виконай `fakecam --doctor`. Мікрофон без читача засинає, цьому запобігає `parec`.
</details>

<details>
<summary>TikTok: SSL error / Unable to download</summary>

```bash
yt-dlp -U
pip install -U "yt-dlp[default,curl-cffi]"
```

Можна також спробувати VPN. Вже скачане відео береться з кешу.
</details>

Лог: `~/.cache/fakecam/fakecam.log`

## 📋 Сумісність

Linux із PulseAudio або PipeWire (`pipewire-pulse`) і модулем `v4l2loopback`. macOS, Windows і чистий ALSA не підтримуються.

## 📄 Ліцензія

[MIT](LICENSE) © Volod3
