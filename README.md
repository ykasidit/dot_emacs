My favorite flavor of vanilla emacs
==============

My .emacs file with shaman theme, LSP - used regularly fro Python, C and Rust dev.

Usage
------

- backup your existing .emacs
  ```
  cd ~
  mv .emacs .emacs_backup
  ```
- clone this repo
  ```
  git clone git@github.com:ykasidit/dot_emacs.git
  ```
- make a link to this repo's .emacs in home
  ```
  ln -s dot_emacs/.emacs
  ```
- start emacs, install stuff that/if it complains missing (or remove/edit from .emacs as you prefer)

  (In my case I prefer to start from terminal as some LSP servers somehow have issues when start emacs from gui/menu)

  ```
  emacs
  ```
  

Personal desktop preferences
------

### Sharp system-wide font scaling (MATE / X11)

The display settings only offer 100% or 200% scaling. To get sizes in between,
change the font DPI instead. Text is then rendered natively at the larger size
and stays sharp. Pick a DPI that puts the 11pt UI font on a whole pixel size:

    px = pt * dpi / 72   ->   dpi = 72 * px / 11

| UI font (11pt) | DPI      | approx. scale |
|----------------|----------|---------------|
| ~14.7px (default) | 96    | 1.0x          |
| 16px           | 104.73   | 1.09x         |
| **17px**       | **111.27** | **1.16x (my laptop, 1920x1200 14")** |
| 18px           | 117.82   | 1.23x         |

```
gsettings set org.mate.font-rendering dpi 111.27   # Xft.dpi follows automatically
xrdb -query | grep -i dpi                          # verify
gsettings set org.mate.font-rendering dpi 96.0     # revert
```

Restart open apps (Chromium, Emacs, JetBrains) to pick up the change.
