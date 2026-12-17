# Omarchy AirPlay Receiver

Turn your Omarchy desktop into a reliable **AirPlay receiver** for iPhone, iPad, and Mac — right from the Omarchy bar.

Built around [UxPlay](https://github.com/FDH2/UxPlay) and GStreamer, this plugin handles **screen mirroring**, **YouTube / HLS video casting**, and **AirPlay audio** with one-click bar controls, live stream telemetry, and a hardware-agnostic patch set that fixes the common YouTube HLS corruption/lag bugs on Linux.

![AirPlay Receiver popup in Omarchy](preview.png)

## Highlights

- **Bar widget & live popup** — left-click to open controls and see active session details (mode, client IP, resolution/codec/bitrate, active GStreamer decoder); right-click to toggle the receiver on/off.
- **Hardware-agnostic** — works across **AMD, Intel, NVIDIA, and CPU-only** setups on both Wayland/XWayland and multi-monitor displays. Choose `auto` (default) or explicitly pick `xvimagesink`, `waylandsink`, `glimagesink`, `vaapisink`, or `vulkansink`, plus an optional `-avdec` software-decode fallback.
- **Smooth YouTube & HLS casting (with included UxPlay patch)** — fixes three major Linux/GStreamer HLS issues out of the box:
  - **YouTube MPEG-TS continuity fix:** strips YouTube's malformed 0-payload stuffing packets (`afc=3, adaptation_field_length=183`) and keeps MPEG-TS continuity counters continuous across HLS segment boundaries inside `tsdemux`, eliminating the every-5-second frame drops and pixel corruption.
  - **Single-variant SDR-first HLS selection:** keeps one optimal SDR H.264 (or HD VP9/HEVC fallback) variant in `master.m3u8` within your configured bitrate cap, preventing `hlsdemux2` mid-stream codec/resolution switches, 10-bit HDR conversion overhead, and slow software AV1 stalls.
  - **Generic HLS & direct video URL support:** supports non-YouTube HLS services with relative playlist URIs and direct browser video URLs, plus multi-monitor primary-display fullscreen and optional landscape aspect-ratio crop for wide iPhone screens.
- **Theme, bar & language native** — follows Omarchy themes live, works on horizontal and vertical bars, ships English and Russian translations (`i18n/`), and exposes IPC commands for Hyprland keybindings.

## Requirements

- **Omarchy** with a plugin-capable `omarchy-shell` (Omarchy 4.5 / 4.6+)
- **Avahi** (`avahi-daemon`) running so Apple devices can discover your computer via mDNS
- **GStreamer** runtime plugins (`gstreamer`, `gst-plugins-base`, `gst-plugins-good`, `gst-plugins-bad`, `gst-libav`)
- **UxPlay** — either:
  - **Recommended:** build the patched UxPlay `v1.73.7` locally into `~/.local/bin/uxplay` using the included `bin/build-uxplay.sh` script (no root needed for building; pins exact upstream commit `df67c212a433cf6dda3676dd40c097900d24e645` and compiles portably with `-DNO_MARCH_NATIVE=ON`), **or**
  - **Stock UxPlay:** install `uxplay` from the AUR if you only need standard mirroring/audio.

### 1. Install system dependencies (Arch / Omarchy)

```bash
sudo pacman -S --needed \
  base-devel cmake pkgconf openssl libplist avahi \
  gstreamer gst-plugins-base gst-plugins-good gst-plugins-bad gst-libav
```

*(Optional: for GPU hardware decoding or fast software AV1 decoding on systems that support it, you can also install `gst-plugin-va` and/or `gst-plugin-dav1d`.)*

Enable Avahi mDNS discovery:

```bash
sudo systemctl enable --now avahi-daemon
```

### 2. Install the plugin

```bash
omarchy plugin add https://github.com/MrFaul-tests/omarchy-airplay-receiver --enable
```

### 3. Build patched UxPlay (recommended for YouTube/HLS & fullscreen fixes)

```bash
~/.config/omarchy/plugins/io.github.mrfaul-tests.airplay-receiver/bin/build-uxplay.sh
```

This clones `FDH2/UxPlay` at pinned commit `df67c212a433cf6dda3676dd40c097900d24e645` (`v1.73.7`), applies `patches/uxplay-omarchy.patch`, compiles a portable binary (`-DNO_MARCH_NATIVE=ON`), and installs it to `~/.local/bin/uxplay` without modifying any system files.

*(If you already run a standalone `uxplay.service` systemd unit, stop/disable it first so it does not compete for AirPlay ports.)*

### 4. Firewall rules (UFW)

When **Use fixed firewall ports** is enabled (default), open the fixed UxPlay ports on your local network:

```bash
sudo ufw allow 7000,7001,7100/tcp comment 'AirPlay Receiver'
sudo ufw allow 6000,6001,7011/udp comment 'AirPlay Receiver'
sudo ufw allow 5353/udp comment 'mDNS Avahi'
```

## Configuration

All options can be configured in the Omarchy plugin settings UI or under the widget entry in `~/.config/omarchy/shell.json`:

| Key | Default | Description |
| --- | --- | --- |
| `uxplayPath` | `""` | Custom path to `uxplay` (empty auto-detects `~/.local/bin/uxplay`, then `PATH`). |
| `receiverName` | `""` | AirPlay name advertised on your LAN (empty uses your hostname). |
| `autoStart` | `false` | Automatically start the receiver when `omarchy-shell` launches. |
| `fullscreen` | `true` | Start video windows fullscreen (`F11` or `Left Alt+Enter` toggles fullscreen). |
| `hlsSupport` | `true` | Enable AirPlay HLS video casting (`-hls`) for YouTube and compatible apps. |
| `hlsMaxKbps` | `8000` | Target HLS bitrate cap in kbps (`0` = unlimited, `4000` ≈ 720p, `8000` ≈ 1080p60). |
| `hlsBufferMs` | `5000` | Network buffer duration in ms for GStreamer `playbin3` (patched UxPlay). |
| `fixedPorts` | `true` | Use fixed ports (`-p`) for predictable firewall rules. |
| `noFreeze` | `true` | Close the video window cleanly when the sender disconnects (`-nofreeze`). |
| `h265Mirror` | `false` | Allow H.265/HEVC screen mirroring (`-h265`). |
| `landscapeAspect` | `"1.97"` | Optional side crop for wide iPhone landscape mirroring: `"off"`, `"1.97"`, or `"1.78"`. |
| `videoSink` | `"auto"` | GStreamer sink: `"auto"`, `"xvimagesink"`, `"waylandsink"`, `"glimagesink"`, `"vaapisink"`, or `"vulkansink"`. |
| `softwareDecode` | `false` | Force FFmpeg software decoding (`-avdec`) if a GPU driver causes issues. |
| `preferredLang` | `""` | Preferred audio language list for multi-audio YouTube HLS (e.g. `"en"` or `"en:de"`). |

### IPC & Keybindings

Bind a Hyprland key or script directly to the plugin service:

```bash
omarchy-shell io.github.mrfaul-tests.airplay-receiver toggle
omarchy-shell io.github.mrfaul-tests.airplay-receiver start
omarchy-shell io.github.mrfaul-tests.airplay-receiver stop
omarchy-shell io.github.mrfaul-tests.airplay-receiver status
```

## Removal

Remove the plugin from Omarchy:

```bash
omarchy plugin remove io.github.mrfaul-tests.airplay-receiver
```

If you built the patched binary with `bin/build-uxplay.sh`, you can also remove it and its cache directory:

```bash
rm -f ~/.local/bin/uxplay
rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/omarchy-airplay-receiver"
```

## Credits & License

- Powered by [UxPlay](https://github.com/FDH2/UxPlay) (copyright F. Duncanh & contributors).
- Licensed under **GNU GPL-3.0-or-later** — see [LICENSE](LICENSE).

---

If this plugin makes casting from your iPhone, iPad, or Mac to Omarchy smoother, a ⭐ on GitHub is always appreciated — it helps other Omarchy users discover it!
