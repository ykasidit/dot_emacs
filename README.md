My favorite flavor of vanilla emacs
==============

My .emacs file with shaman theme, LSP - used regularly for Python, C, Rust and Android (Java/Kotlin) dev,
plus running the claude CLI in vterm. Some IntelliJ/Android Studio habits, with much less RAM.
Used with Emacs 30.2 on Linux.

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
- install the Emacs packages that `.emacs` doesn't install by itself, with `M-x package-install`:
  `lsp-mode` (needed to start), `counsel` (brings ivy and swiper), `vterm`, `rustic`, `kotlin-mode`
  and `color-theme-modern` (has the shaman theme)
- install the external tools you need

  | Tool | For |
  |------|-----|
  | [ripgrep](https://github.com/BurntSushi/ripgrep) (`rg`) | `C-S-f`, `C-x C-f` |
  | `clangd` (at `/usr/bin/clangd`), `gopls`, `rust-analyzer`, `jedi-language-server` | C, Go, Rust, Python LSP |
  | [kmp-lsp](https://github.com/Hessesian/kmp-lsp) (on PATH or in `~/.cargo/bin`; used with 0.27.0) | Java/Kotlin LSP |
  | [emacs-lsp-booster](https://github.com/blahgeek/emacs-lsp-booster) | optional, faster LSP |
  | [claude](https://claude.com/claude-code) | `claudia`, `C-c c` |

- start emacs, install stuff that/if it complains missing (or remove/edit from .emacs as you prefer)

  (In my case I prefer to start from terminal as some LSP servers somehow have issues when start emacs from gui/menu)

  ```
  emacs
  ```

Keys
------

| Key | Does |
|-----|------|
| `C-S-f` | search text in files under the current buffer's directory (`C-u` first: ask for the directory) |
| `C-x C-f` | find a file by name in all subdirectories of where Emacs started (`C-u` first: plain find-file) |
| `C-x f` | plain find-file |
| `M-.` / `M-?` | LSP go to definition / find references |
| `C-c t` | run the JVM test at point, or the whole class when outside a test |
| `C-c T` | run the last JVM test again |
| click, or `RET` in vterm copy mode (`C-c C-t`) | open the file path there |
| `M-arrows` | move between windows |
| `S-C-arrows` | resize the window |
| `C-c c` | claude-code.el commands |

Features
------

### Search in files (`C-S-f`)

Incremental ripgrep search like IntelliJ's Find in Files. Skips binary, hidden and
.gitignore'd files, PDFs, minified js and source maps.

### Find file (`C-x C-f`)

Incremental file name match like IntelliJ's. Space-separated words match in any order,
ignoring case. Includes dotfiles; skips `.git` and .gitignore'd files. Text that matches no
file creates a new one.

From `*scratch*` it loads nothing and runs plain find-file instead; the directory you open
(or that of the file you open) is then the root for later searches.

### LSP

Starts by itself for Python (jedi), C (clangd), Go, Rust (rustic) and Java/Kotlin, with inlay
hints on, and goes through emacs-lsp-booster when that is installed.

### Android Java/Kotlin

Uses kmp-lsp, a native tree-sitter server (no JVM, no Gradle), in any project with a
`settings.gradle` or `settings.gradle.kts`. It goes by syntax rather than full types, so
matches can be less exact than Android Studio's, and it shows no diagnostics. About 1.5 GB RAM
idle on a large app, up to about 2.6 GB.

kmp-lsp 0.27 crashes (exit 101) when the editor is slow to answer its startup progress request,
so `.emacs` never answers it.

### Run JVM unit tests

Java/Kotlin files under `src/test` get clickable `▶ Run test` and `▶ Run all tests in class`
lines, updated on save. Tests run with `./gradlew :module:testDebugUnitTest` (so modules need a
debug variant), and the `*jvm-test*` buffer shows:

- PASSED / FAILED for each test, and a RESULT line with totals
- each test's full stdout and stderr, and full stack traces
- links in compiler errors, and in stack traces for your own packages, which you list in the
  optional `~/.emacs.d/local.el` (not in this repo):
  ```
  (setq my-jvm-test-packages '("com.example"))
  ```

The output comes from `bin/jvm-test-log.init.gradle`; the project itself isn't changed. The Gradle
daemon quits after 3 idle minutes to give its RAM back.

### vterm

- file paths in the output open in another window: `a/b.kt`, `a/b.kt:12`, `a/b.kt:12:3` and
  `a/b.kt#L12`, relative to the terminal's directory or its parents
- tuned so that the claude CLI's screen doesn't bounce or flicker, with 100000 lines of scrollback
- programs started in it open their editor in this Emacs (`emacsclient`)

### Other

- backups go to `~/.emacs.d/emacs-backup` instead of next to the file
- Linux kernel style (tabs) for C
- typing replaces the selection; no tool bar, menu bar or startup screen
- nvm's node is put on PATH, also when Emacs starts from the gui/menu

Scripts
------

Link them into your PATH, for example `ln -s ../dot_emacs/bin/claudia ~/bin/`.

- `bin/claudia` - claude CLI with the Opus model and reduced motion (`bin/claudia_settings.json`)
- `bin/magy` - Antigravity CLI (`agy`) with `--dangerously-skip-permissions`

**Both skip all permission prompts**, so only use them where you accept that.

Parked
------

`parked/` has a heavier, type-aware Java/Kotlin setup (jdtls + JetBrains kotlin-lsp, without
Gradle). It isn't loaded, because it used too much CPU and RAM, and it needs both servers downloaded again.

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
