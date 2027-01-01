# MovementHUD

![Downloads](https://img.shields.io/github/downloads/FemboyKZ/movementhud/total?style=flat-square) ![Last commit](https://img.shields.io/github/last-commit/FemboyKZ/movementhud?style=flat-square) ![Open issues](https://img.shields.io/github/issues/FemboyKZ/movementhud?style=flat-square) ![Closed issues](https://img.shields.io/github/issues-closed/FemboyKZ/movementhud?style=flat-square) ![Size](https://img.shields.io/github/repo-size/FemboyKZ/movementhud?style=flat-square) ![GitHub Workflow Status](https://img.shields.io/github/actions/workflow/status/FemboyKZ/movementhud/build.yml?style=flat-square)

A versatile SourceMod plugin providing customizable displays for player movement.

FKZ fork of LoB fork. Some changes taken from [AXE fork](https://github.com/cinyan10/movementhud).

## **Installation**

Requires [MovementAPI](https://github.com/FemboyKZ/movementapi) and [GOKZ](https://github.com/KZGlobalTeam/gokz).
SM 1.12+

1. Download the [latest release](https://github.com/FemboyKZ/movementhud/releases)
2. Extract all the files into `csgo`

> :warning: **If you are using KZTimer**: This doesn't work.

## **Differences** - FKZ

- Distance prediction for jumpstats based on [7yPh00N's plugin](https://github.com/7yPh00N/Distance_Prediction_Plugin)
- Edge at takeoff, as jumpstats measures it, how many ticks early the jump was, and how far past the edge you landed
- Jumpbug timing, as an option of the jumpbug indicator: how many ticks early or late you uncrouched for a jumpbug you missed, and whether the fall had a tick that could jumpbug at all
- Pixelsurf, edgebug, texturebug and head bounce indicators
- Minijump indicator: CJ no longer lights for a minijump
- Dead strafe indicator and speed color: shows in vanilla mode while the engine cuts air acceleration near the top of a jump
- Stamina indicator: how high you jump compared to full stamina, in vanilla mode
- W release: how many ticks early or late you released W for a long jump, ladder jump, or weird jump
- Ladder glide grab timing: how many ticks after your jump you grabbed the ladder, negative if you grabbed it first
- Kept pre, as an option in place of takeoff speed after a bhop: the speed your prekeep gives you in KZT, or that you'd keep through a perf in SKZ
- Energy, all the time or in place of distance prediction while you slide: your height above the takeoff plus the height your speed is worth, in another color while you lose some, such as on a bad board
- Shorter preference codes that include every setting. Codes from the older versions and forks (Sikari, zer0.k, AXE, and FKZ) still load. If one was cut off, the settings before the cut load
- Lots of fixes

Credits to misscatmint for many of these.

## **Differences** - LoB

- Is now fully integrated into GOKZ, no tracking module required.
- MHUD options in `!options` removed, however still available with !mhud as usual.
- Add first tick gain indicator (usually indicating W release and strafe key press at the same time).
- Fix MHUD key display wiggling around, especially with mouse display on for 1080p/1440p resolutions.
- Fix MHUD display taking over GOKZ's display, hiding features like race announcements.
- Better GOKZ replay bot integration.
- Add more color by speed options.
- Slightly increase display quality.

## **Differences** - AXE

- JB and PERF indicator colors.
- Pref handling bugfix.
