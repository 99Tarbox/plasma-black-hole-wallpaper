# Black Hole - live wallpaper for KDE Plasma 6

A ray-traced rotating (Kerr) black hole with an animated accretion disk.
It is computed live, not a video, so there is no loop point. Built with Claude (AI).

![Screenshot](screenshot.jpg)

## Install
Download `black-hole-wallpaper.zip` from the Releases page (or clone this repository), unzip it, and in that folder run:

    kpackagetool6 -t Plasma/Wallpaper -i package

Then right-click the desktop > Desktop and Wallpaper > Wallpaper type > Black Hole.
Spin, view angle, tilt, temperature, brightness, speed, position and frame rate are in the same window.

## Update / remove
    kpackagetool6 -t Plasma/Wallpaper -u package
    kpackagetool6 -t Plasma/Wallpaper -r local.blackhole

After an update, log out and in (or restart plasmashell) to load it.

## Requirements
- KDE Plasma 6 and a reasonably strong GPU. Light paths are traced once at start-up; after that each frame is cheap.
- Built and tested only on Plasma 6.8.4, Qt 6.12.1, Wayland, NVIDIA RTX 5070 Ti. Other setups are untested.
- Roughly 1 GB or more of video memory at 1440p/4K.
- If the shaders do not load on your Qt version, rebuild them: `./build.sh`
  (needs qt6-shadertools, python and numpy; edit the path to `qsb` if your distro puts it elsewhere).

## What is real and what is not
Real: Kerr light bending, shadow shape, disk images and photon ring, orbital speeds, Doppler and gravitational
colour/brightness shifts, Page-Thorne temperature profile, light travel delay.
Artistic: peak gas temperature (4800 K by default), gas texture (procedural, not a fluid simulation), starfield, glow.

License: GPL-2.0-or-later
