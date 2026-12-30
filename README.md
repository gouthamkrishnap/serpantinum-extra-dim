# Extra dim

Dims a screen below its lowest brightness, from a card on Settings > Display.

Needs Serpantinum 2.8.3 or newer, serpantinum-gamma and gdbus (part of GLib).

## Install

    serpantinum plugin install gouthamkrishnap/serpantinum-extra-dim

## Commands

Leave out the screen name to change every screen. status lists the names.

    serpantinum plugin ipc goutham.extra-dim toggle [screen]
    serpantinum plugin ipc goutham.extra-dim on [screen]
    serpantinum plugin ipc goutham.extra-dim off [screen]
    serpantinum plugin ipc goutham.extra-dim set <0-100> [screen]
    serpantinum plugin ipc goutham.extra-dim step <10 or -10> [screen]
    serpantinum plugin ipc goutham.extra-dim status [screen]

## If a screen stays dim

Run `serpantinum gamma reset`. This can be needed after a shell crash, or if you
switch off the plugin's permission while a screen is dimmed. While the plugin is
on it restores the dim after a reset, so use off or disable the plugin to stop it.

## Limits

If your compositor refuses gamma control, nothing darkens and the card does not
say so. status from serpantinum-gamma shows "blocked true".
