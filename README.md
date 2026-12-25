# Black Hole - live wallpaper for KDE Plasma 6

A ray-traced rotating (Kerr) black hole with an animated accretion disk.
It is computed live, not a video, so there is no loop point. Built with Claude (AI).

![Screenshot](screenshot.jpg)

## Install
Download `black-hole-wallpaper.zip` from the Releases page (or clone this repository), unzip it, and in that folder run:

    kpackagetool6 -t Plasma/Wallpaper -i package

Then right-click the desktop > Desktop and Wallpaper > Wallpaper type > Black Hole.
Spin, view angle, tilt, temperature, brightness, speed, position and frame rate are in the same window.

### OLED mode
Tick "OLED mode (true black background)" for a pure black sky. It turns off the faint background clouds and the
soft glow around the disk, and keeps the stars and light bending. Off by default.
Contributed by [@wetpretzel2](https://github.com/wetpretzel2).

### Pausing to save power
"Pause the animation when" in the same window has three choices (or untick it to never pause):
- A full-screen window is on this monitor: keeps moving behind normal and maximized windows.
- A maximized or full-screen window is on this monitor (default).
- The desktop is not in focus: pauses on all monitors while you use any window, whatever its size.

## Update / remove
    kpackagetool6 -t Plasma/Wallpaper -u package
    kpackagetool6 -t Plasma/Wallpaper -r local.blackhole

After an update, log out and in (or restart plasmashell) to load it.

## Requirements
- KDE Plasma 6 and a reasonably strong GPU. Light paths are traced once at start-up; after that each frame is cheap.
- Built and tested on Plasma 6.8.4, Qt 6.12.1, Wayland, NVIDIA RTX 5070 Ti.
- Also reported working by a user on AMD: Radeon RX 9070 XT with a Ryzen 7 7800X3D, on 3440x1440 and 5120x1440 monitors.
  They saw slightly different colours on the 5120x1440 OLED; the cause is not confirmed yet.
- OLED mode was tested by its contributor on a Radeon RX 9070 XT and an Alienware AW2725D 1440p OLED (CachyOS, Wayland).
- Intel graphics and other setups are untested. Reports are welcome under Issues.
- Roughly 1 GB or more of video memory at 1440p/4K.
- If the shaders do not load on your Qt version, rebuild them: `./build.sh`
  (needs qt6-shadertools, python and numpy; edit the path to `qsb` if your distro puts it elsewhere).

## What is real and what is not
Real: Kerr light bending, shadow shape, disk images and photon ring, orbital speeds, Doppler and gravitational
colour/brightness shifts, Page-Thorne temperature profile, light travel delay.
Artistic: peak gas temperature (4800 K by default), gas texture (procedural, not a fluid simulation), starfield, glow.

License: GPL-2.0-or-later
