# Black Hole - live wallpaper for KDE Plasma 6

A ray-traced rotating (Kerr) black hole with an animated accretion disk.
It is computed live, not a video, so there is no loop point. Built with Claude (AI).

![Screenshot](screenshot.jpg)

**[Try it in your browser](https://99tarbox.github.io/plasma-black-hole-wallpaper/)** - nothing to install. It runs on your own graphics card and needs WebGL 2.

**On Windows?** There is a [beta for Lively Wallpaper](#windows-beta). One user reports it working on Windows 10.

## Install
Download `black-hole-wallpaper.zip` from the Releases page (or clone this repository), unzip it, and in that folder run:

    kpackagetool6 -t Plasma/Wallpaper -i package

Then right-click the desktop > Desktop and Wallpaper > Wallpaper type > Black Hole.
Spin, view angle, tilt, temperature, brightness, speed, position and frame rate are in the same window.

### Quality
The first time it starts, a small window asks for a quality on each monitor and suggests one from a quick speed test.
Nothing heavy is drawn until you choose. You can change it later in the same settings window.
- High: full resolution, for a strong graphics card.
- Medium: a little softer, much less work.
- Light: half resolution at 20 frames a second, for built-in or older graphics.

### Low-memory mode
Tick "Low-memory mode" for practically the same picture with much less video memory. It works with every quality level and with OLED mode.
Off by default. Instead of storing the light path of every pixel, it stores small tables and looks each pixel up in them.
- Worth it when video memory is short (games, local AI models), with several or large monitors, or if start-up is slow.
- The larger the screen and the higher the quality, the more it saves. At 1920x1080 on Light it saves almost nothing, and at 1280x720 on Medium or Light it uses slightly more.
- Not a way to make the animation lighter: each frame costs the graphics card about the same or up to a fifth more. For that, pick Light.

Contributed by [@Bramas11](https://github.com/Bramas11).

### If it is too heavy for your computer
Pick Light, or switch to another wallpaper type. If the desktop is too slow to use, press Ctrl+Alt+F3, log in, and run:

    kpackagetool6 -t Plasma/Wallpaper -r local.blackhole
    systemctl --user restart plasma-plasmashell

### OLED mode
Tick "OLED mode (true black background)" for a pure black sky. It turns off the faint background clouds and the
soft glow around the disk, and keeps the stars and light bending. Off by default.
Contributed by [@wetpretzel2](https://github.com/wetpretzel2).

Tick "Softer" under it to keep the glow and the brighter clouds, with true black in the emptier sky.

### Visiting star
Tick "Visiting star" and now and then a star spirals in, feeds a stream of gas into the black hole and is torn apart.
At the default speed the first one shows up about half a minute after the start, takes about 6.5 minutes, and a new one
comes every 10 minutes. Off by default, and not available in low-memory mode. Switching it on or off redoes the start-up work, which takes a few seconds on weak graphics.

### Pausing to save power
"Pause the animation when" in the same window has three choices (or untick it to never pause):
- A full-screen window is on this monitor: keeps moving behind normal and maximized windows.
- A maximized or full-screen window is on this monitor (default).
- The desktop is not in focus: pauses on all monitors while you use any window, whatever its size.

Showing the desktop with Meta+D starts it moving again, whichever you pick (since 1.7.1).

## Update / remove
    kpackagetool6 -t Plasma/Wallpaper -u package
    kpackagetool6 -t Plasma/Wallpaper -r local.blackhole

After an update, log out and in (or restart plasmashell) to load it.

## Windows (beta)
**One user reports it runs fine on Windows 10**, in Lively on High with the visiting star on, with a 12 GB graphics card. Windows 11 has no reports yet. This is a web version of the same wallpaper, for use with
[Lively Wallpaper](https://github.com/rocksdanister/lively), a free, open-source app. It uses the same drawing code.

1. Install Lively Wallpaper.
2. Download `black-hole-windows-beta.zip` from the [beta release](https://github.com/99Tarbox/plasma-black-hole-wallpaper/releases/tag/windows-beta-1). Do not unzip it.
3. Drag the zip into the Lively window, then pick Black Hole.

The settings are in Lively's own menu for the wallpaper, and Lively decides when to pause it. Quality is chosen by a quick speed test;
if it is too heavy, set it to Light.

What I tested myself, on Linux only: the picture matches the Plasma version (at least 99.9% of pixels identical), and it ran correctly in a Windows build of
Chromium using Direct3D 11 under Wine. I have not tested Lively itself or real Windows graphics drivers, and there are no reports yet for Intel graphics on Windows.
If you try it, please open an issue and say which graphics card you have and whether it worked.

The code is in `web/`. `build_web.py` makes its shaders from `src/`, and `build_lively.py` packs the zip (needs python and node).

## Requirements
- KDE Plasma 6 and working graphics drivers. Light paths are traced once at start-up, in small pieces; after that each frame is cheap.
- Measured on weak built-in graphics (Radeon 610M, two compute units) at 1440p: Light used about 25% of it and Medium about 56%. High is too slow there.
- Built and tested on Plasma 6.8.4, Qt 6.12.1, Wayland, NVIDIA RTX 5070 Ti.
- Also reported working by a user on AMD: Radeon RX 9070 XT with a Ryzen 7 7800X3D, on 3440x1440 and 5120x1440 monitors.
  They saw slightly different colours by eye on the 5120x1440 OLED; their screenshots look normal, so the monitor is the likely cause.
  The same user runs the "Softer" OLED option and the visiting star on that monitor, a Samsung G9 OLED (32:9), and says
  version 1.5, which corrected the star size on ultrawides, made it a lot better there.
- OLED mode was tested by its contributor on a Radeon RX 9070 XT and an Alienware AW2725D 1440p OLED (CachyOS, Wayland).
- Also reported working by a user on a laptop with built-in Intel graphics (Core Ultra 5 235U). Low-memory mode on Intel is untested.
- Other setups are untested. Reports are welcome under Issues.
- On High, roughly 1 GB or more of video memory at 1440p/4K. Medium, Light and low-memory mode need less.
- If the shaders do not load on your Qt version, rebuild them: `./build.sh`
  (needs qt6-shadertools, python and numpy; edit the path to `qsb` if your distro puts it elsewhere).

## What is real and what is not
Real: Kerr light bending, shadow shape, disk images and photon ring, orbital speeds, Doppler and gravitational
colour/brightness shifts, Page-Thorne temperature profile, light travel delay.
Artistic: peak gas temperature (4800 K by default), gas texture (procedural, not a fluid simulation), starfield, glow.

Visiting star: its orbital speed at each distance, the light bending, and the colour and dimming of gas on its final plunge
are real. Its size and brightness, how fast it spirals in (greatly sped up), and the look of the stream and the break-up are artistic.

How heavy are they? The picture itself works at any mass, but the star narrows it down. Its size and the distance where it tears apart
fit a black hole of roughly 11,000 solar masses and a white dwarf of about 0.8 solar masses. This is an estimate: the star tears apart
gradually, so about 6,000 to 15,000 and 0.5 to 1.2 would also fit. At 11,000 solar masses, the default speed is about 12 times slower than real life
(apart from the star's fall, which is sped up as noted above).

License: GPL-2.0-or-later
