;; --- Environment overrides ---
(setenv "LSP_USE_PLISTS" "true")
(setenv "BUILDKIT_PROGRESS" "plain")
;; vterm children (claude's Ctrl+O v, git, etc.) open files in this Emacs
(setenv "EDITOR" "emacsclient")
(setenv "VISUAL" "emacsclient")
(require (quote server))
(unless (server-running-p) (server-start))
;; GUI Emacs doesn't source the shell profile, so nvm's node bin is invisible
;; (breaks agent-shell's claude-agent-acp lookup). Put it on PATH/exec-path.
;; ponytail: picks last dir lexicographically; fine with one node version
(let ((node-bin (car (last (file-expand-wildcards "~/.nvm/versions/node/*/bin")))))
  (when node-bin
    (setenv "PATH" (concat node-bin ":" (getenv "PATH")))
    (add-to-list 'exec-path node-bin)))

;; Keep vterm TUIs (e.g. claude) from recentering-jumping on rapid redraws
(add-hook 'vterm-mode-hook
          (lambda ()
            (setq-local scroll-conservatively 101)
            (setq-local scroll-margin 0)
            (setq-local scroll-step 1)
            ;; stop sub-line vertical "bounce" while the TUI repaints
            (setq-local auto-window-vscroll nil)
            (setq-local fast-but-imprecise-scrolling t)
            ;; THE main bounce fix: when the cursor lands on the last,
            ;; partially-clipped screen line (where claude's spinner/status
            ;; block sits), Emacs scrolls up to fully reveal it, the TUI
            ;; repaints, and it scrolls back — that oscillation is the bounce.
            ;; Letting the bottom line stay partially visible kills it.
            (setq-local make-cursor-line-fully-visible nil)
            ;; pin scrolling to the minimum, never recenter/aggressive-scroll
            (setq-local scroll-up-aggressively 0.0)
            (setq-local scroll-down-aggressively 0.0)
            ;; if a status line ever wraps at the window edge the buffer
            ;; height oscillates by a line -> bounce; truncate instead
            (setq-local truncate-lines t)
            ;; don't force point to bottom on every output chunk (claude-code.el
            ;; does the same); the TUI positions its own cursor
            (setq-local vterm-scroll-to-bottom-on-output nil)
            ;; let vterm own the cursor: emacs blink/cursor redraws add bounce
            (setq-local cursor-type nil)
            (setq-local blink-cursor-mode nil)
            (setq-local cursor-in-non-selected-windows nil)
            ;; uniform line height: glyph fallback fonts (spinner symbols) must
            ;; not stretch a line and shift everything below it
            (setq-local line-spacing nil)))
(setq vterm-ignore-blink-cursor t)

;; vterm output cadence: batch burst redraws so the full-screen TUI doesn't
;; flicker. Default 0.1 is fine; a touch higher coalesces more without
;; noticeable lag. (Do NOT set nil/lower — that worsens flicker.)
(setq vterm-timer-delay 0.15)

;; keep enough scrollback to browse old claude output (default is 1000 lines)
(setq vterm-max-scrollback 100000)

;; -*- lexical-binding: t; -*-
(require 'package)

(setq package-archives
      '(("melpa" . "https://melpa.org/packages/")
        ("melpa-stable" . "https://stable.melpa.org/packages/")
        ("gnu" . "https://elpa.gnu.org/packages/")))

(setq flycheck-navigation-minimum-level 'error)

(package-initialize)
(unless package-archive-contents
  (package-refresh-contents))

(require 'lsp-mode)
(use-package lsp-jedi
  :ensure t)
(add-hook 'python-mode-hook #'lsp)
(add-hook 'c-mode-hook #'lsp)
(add-hook 'go-mode-hook #'lsp)
(add-to-list 'lsp-disabled-clients 'pylsp)


(defun lsp-booster--advice-json-parse (old-fn &rest args)
  "Try to parse bytecode instead of json."
  (or
   (when (equal (following-char) ?#)
     (let ((bytecode (read (current-buffer))))
       (when (byte-code-function-p bytecode)
         (funcall bytecode))))
   (apply old-fn args)))
(advice-add (if (progn (require 'json)
                       (fboundp 'json-parse-buffer))
                'json-parse-buffer
              'json-read)
            :around
            #'lsp-booster--advice-json-parse)

(defun lsp-booster--advice-final-command (old-fn cmd &optional test?)
  "Prepend emacs-lsp-booster command to lsp CMD."
  (let ((orig-result (funcall old-fn cmd test?)))
    (if (and (not test?)                             ;; for check lsp-server-present?
             (not (file-remote-p default-directory)) ;; see lsp-resolve-final-command, it would add extra shell wrapper
             lsp-use-plists
             (not (functionp 'json-rpc-connection))  ;; native json-rpc
             (executable-find "emacs-lsp-booster"))
        (progn
          (when-let ((command-from-exec-path (executable-find (car orig-result))))  ;; resolve command from exec-path (in case not found in $PATH)
            (setcar orig-result command-from-exec-path))
          (message "Using emacs-lsp-booster for %s!" orig-result)
          (cons "emacs-lsp-booster" orig-result))
      orig-result)))
(advice-add 'lsp-resolve-final-command :around #'lsp-booster--advice-final-command)

(setq inhibit-startup-message t) ; Disable startup message
(delete-selection-mode 1)
(tool-bar-mode 0)
(menu-bar-mode 0)
(add-to-list 'custom-theme-load-path "~/.emacs.d/themes/") 

(global-set-key (kbd "S-C-<left>") 'shrink-window-horizontally)
(global-set-key (kbd "S-C-<right>") 'enlarge-window-horizontally)
(global-set-key (kbd "S-C-<down>") 'shrink-window)
(global-set-key (kbd "S-C-<up>") 'enlarge-window)

(global-set-key [M-left] 'windmove-left)          ; move to left windnow
(global-set-key [M-right] 'windmove-right)        ; move to right window
(global-set-key [M-up] 'windmove-up)              ; move to upper window
(global-set-key [M-down] 'windmove-down)          ; move to downer window

;; backup in one place. flat, no tree structure
(setq backup-directory-alist '(("" . "~/.emacs.d/emacs-backup")))

(setq compile-command "make")
(setq gc-cons-threshold 3500000)

(defun c-lineup-arglist-tabs-only (ignored)
  "Line up argument lists by tabs, not spaces"
  (let* ((anchor (c-langelem-pos c-syntactic-element))
	 (column (c-langelem-2nd-pos c-syntactic-element))
	 (offset (- (1+ column) anchor))
	 (steps (floor offset c-basic-offset)))
    (* (max steps 1)
       c-basic-offset)))

(add-hook 'c-mode-common-hook
          (lambda ()
            ;; Add kernel style
            (c-add-style
             "linux-tabs-only"
             '("linux" (c-offsets-alist
                        (arglist-cont-nonempty
                         c-lineup-gcc-asm-reg
                         c-lineup-arglist-tabs-only))))))

(add-hook 'c-mode-hook
          (lambda ()
            (let ((filename (buffer-file-name)))
              ;; Enable kernel mode for the appropriate files
              (when (and filename
                         (string-match (expand-file-name "/")
                                       filename))
                (setq indent-tabs-mode t)
                (c-set-style "linux-tabs-only")))))
(setq lsp-clients-clangd-executable "/usr/bin/clangd")
(setq-default search-invisible t)
(setq compilation-skip-threshold 2)
(setq lsp-inlay-hint-enable t)
(lsp-inlay-hints-mode 1)


;; rg skips binary (NUL-containing), hidden and .gitignore'd files by default; the
;; globs drop non-source files that can still look like text to rg.
(setq counsel-rg-base-command "rg --no-heading --line-number --with-filename --max-columns 240 --color never --no-messages -g '!*.pdf' -g '!*.min.js' -g '!*.map' %s . || true")
(defun my-counsel-rg-here ()
  "Run `counsel-rg' under the current buffer's directory, not the git root.
With a prefix argument, prompt for the directory instead."
  (interactive)
  (counsel-rg nil (unless current-prefix-arg default-directory)))
(define-key global-map (kbd "C-S-f") 'my-counsel-rg-here)

(defvar my-find-file-root nil
  "Directory opened from *scratch*; overrides the directory Emacs was started in.")
(defun my-find-file-candidates ()
  "Files under `default-directory', then their dirs (trailing /), \"./\" first.
Includes dotfiles; skips .git and .gitignore'd files.  Dirs are those holding
at least one listed file, so ignored or empty dirs don't show."
  (let ((files (process-lines-ignore-status "rg" "--files" "--no-messages"
                                            "--hidden" "-g" "!.git"))
        (seen (make-hash-table :test #'equal))
        dirs)
    (dolist (f files)
      (let ((d (file-name-directory f)))
        (while (and d (not (gethash d seen)))
          (puthash d t seen)
          (push d dirs)
          (setq d (file-name-directory (directory-file-name d))))))
    (cons "./" (append (sort dirs #'string<) files))))
(defun my-find-file-dir-transformer (cand)
  "Show directory candidates in the dired directory face."
  (if (string-suffix-p "/" cand)
      (propertize cand 'face 'ivy-subdir)
    cand))
(with-eval-after-load 'ivy
  (ivy-configure 'my-find-file-in-start-dir
    :display-transformer-fn #'my-find-file-dir-transformer))
(defun my-find-file-in-start-dir ()
  "Incrementally match files in all subdirs of `my-find-file-root'.
That defaults to the directory Emacs was started in.  From *scratch*, run plain
`find-file' instead, and use the directory opened as the root from then on.
Directories are listed too, with a trailing /, and open in dired; \"./\" is the
root itself.  Space-separated words match in any order.  Text matching no file
creates a new one, relative to that directory.  With a prefix argument, run plain `find-file'."
  (interactive)
  (cond
   (current-prefix-arg
    (let ((current-prefix-arg nil))
      (call-interactively #'find-file)))
   ((equal (buffer-name) "*scratch*")
    (call-interactively #'find-file)
    ;; a dired buffer's or a file's own directory
    (unless (equal (buffer-name) "*scratch*")
      (setq my-find-file-root default-directory)))
   (t
    (require 'counsel)
    (let* ((root (or my-find-file-root command-line-default-directory))
           (default-directory root)
           (ivy-case-fold-search-default 'always))
      (ivy-read (format "Find file in %s: " (abbreviate-file-name root))
                (my-find-file-candidates)
                :re-builder #'ivy--regex-ignore-order
                :action (lambda (f) (find-file (expand-file-name f root)))
                :history 'file-name-history
                :caller 'my-find-file-in-start-dir)))))
(define-key global-map (kbd "C-x C-f") 'my-find-file-in-start-dir)
(define-key global-map (kbd "C-x f") 'find-file) ; plain find-file (was set-fill-column)

;; vterm: open file paths (a/b.kt, a/b.kt:12, a/b.kt:12:3, a/b.kt#L12) with a click,
;; or with RET in copy mode (C-c C-t)
(defun my-vterm-path-at-point ()
  "Return (FILE LINE COL) for an existing file named at point, or nil."
  (save-excursion
    (let ((pos (point)) (case-fold-search nil) found)
      (goto-char (line-beginning-position))
      (while (and (not found)
                  (re-search-forward
                   "\\([[:alnum:]_./~+@%-]+\\)\\(?:\\(?::\\|#L\\)\\([0-9]+\\)\\(?::\\([0-9]+\\)\\)?\\)?"
                   (line-end-position) t))
        (when (<= (match-beginning 0) pos (1- (match-end 0)))
          (let* ((line (match-string 2)) (col (match-string 3))
                 ;; drop sentence punctuation after the path
                 (name (replace-regexp-in-string "[.]+\\'" "" (match-string 1)))
                 (rel (not (file-name-absolute-p name)))
                 (file (unless (or (string-empty-p name) (file-remote-p default-directory))
                         (if rel
                             ;; the terminal's directory, then its parents
                             (when-let* ((dir (locate-dominating-file default-directory name)))
                               (expand-file-name name dir))
                           (expand-file-name name)))))
            (setq found (if (and file (file-regular-p file))
                            (list file (and line (string-to-number line))
                                  (and col (string-to-number col)))
                          'none)))))
      (and (consp found) found))))

(defun my-vterm-open-path (path)
  "Open PATH, a list (FILE LINE COL), in another window."
  (find-file-other-window (nth 0 path))
  (when (nth 1 path)
    (goto-char (point-min))
    (forward-line (1- (nth 1 path)))
    (when (nth 2 path) (move-to-column (max 0 (1- (nth 2 path)))))))

(defun my-vterm-return ()
  "In copy mode, open the file path at point, else leave copy mode as usual."
  (interactive)
  (let ((path (and (not (use-region-p)) (my-vterm-path-at-point))))
    (if path (my-vterm-open-path path)
      (call-interactively #'vterm-copy-mode-done))))

(defun my-vterm-click (event)
  "Open the file path clicked on, else do vterm's normal click."
  (interactive "e")
  (let* ((start (event-start event)) (pos (posn-point start))
         (path (and (integer-or-marker-p pos)
                    (with-current-buffer (window-buffer (posn-window start))
                      (save-excursion (goto-char pos) (my-vterm-path-at-point))))))
    (cond (path (select-window (posn-window start)) (my-vterm-open-path path))
          ((bound-and-true-p vterm-copy-mode) (mouse-set-point event))
          (t (vterm-mouse-set-point event)))))

(with-eval-after-load 'vterm
  (define-key vterm-mode-map [mouse-1] #'my-vterm-click)
  (define-key vterm-copy-mode-map [mouse-1] #'my-vterm-click)
  (define-key vterm-copy-mode-map (kbd "RET") #'my-vterm-return)
  (define-key vterm-copy-mode-map [return] #'my-vterm-return))

;; Android Java/Kotlin: kmp-lsp, a native tree-sitter server (no JVM, no Gradle).
;; The heavier but type-aware jdtls + kotlin-lsp setup is in parked/.
(defun my-kmp-lsp-maybe ()
  "Start kmp-lsp in Java/Kotlin files of a Gradle project."
  (when (and buffer-file-name
             (or (locate-dominating-file buffer-file-name "settings.gradle")
                 (locate-dominating-file buffer-file-name "settings.gradle.kts")))
    ;; it only reports syntax errors, and watching 10k files is slow
    (setq-local lsp-diagnostics-provider :none
                lsp-enable-file-watchers nil)
    (lsp-deferred)))
(add-hook 'java-mode-hook #'my-kmp-lsp-maybe)
(add-hook 'kotlin-mode-hook #'my-kmp-lsp-maybe)
(add-to-list 'lsp-language-id-configuration '(kotlin-mode . "kotlin"))
(lsp-register-client
 (make-lsp-client
  :new-connection (lsp-stdio-connection
                   (lambda () (or (executable-find "kmp-lsp")
                                  (expand-file-name "~/.cargo/bin/kmp-lsp"))))
  :major-modes '(java-mode kotlin-mode)
  :priority 1
  ;; kmp-lsp 0.27 waits 500 ms for this reply and panics (exit 101) if it comes later, as
  ;; it does when Emacs is busy.  It copes with no reply at all, so never send one.
  :request-handlers (lsp-ht ("window/workDoneProgress/create" (lambda (&rest _) 'delay-response)))
  :server-id 'kmp-lsp))

;; JVM unit tests: clickable run lines above @Test methods and test classes under src/test,
;; plus C-c t (test at point, or the whole class when outside one) and C-c T (repeat).
(defvar my-jvm-test--class-re
  "^\\(?:public \\|final \\|open \\|internal \\|abstract \\)*class +\\([[:alnum:]_]+\\)")
(defvar my-jvm-test--method-re
  "\\(?:\\_<fun +\\(?:`\\([^`\n]+\\)`\\|\\([[:alnum:]_]+\\)\\)\\|\\_<void +\\([[:alnum:]_]+\\)\\) *(")
(defvar my-jvm-test--init
  (expand-file-name "bin/jvm-test-log.init.gradle" (file-name-directory (file-truename "~/.emacs")))
  "Gradle init script that prints test results and output.")
(defvar my-jvm-test-packages nil
  "Package prefixes, like \"com.example\", whose stack frames become links.
Set in ~/.emacs.d/local.el, which is optional and not in this repo.")
(load "~/.emacs.d/local.el" t t)
(defvar my-jvm-test--last nil "Last (ROOT COMMAND), for `my-jvm-test-repeat'.")

(defun my-jvm-test--unit-file-p ()
  (and buffer-file-name (string-match-p "/src/test/.*\\.\\(java\\|kt\\)\\'" buffer-file-name)))

(defun my-jvm-test--tests ()
  "Return ((POS CLASS METHOD END) ...) for the buffer; METHOD is nil for a class."
  (save-excursion
    (let ((case-fold-search nil) class tests)
      (goto-char (point-min))
      (while (re-search-forward (concat my-jvm-test--class-re "\\|^[ \t]+@Test\\_>") nil t)
        (if (match-beginning 1)
            (progn (setq class (match-string-no-properties 1))
                   (push (list (line-beginning-position) class nil nil) tests))
          (let ((pos (line-beginning-position)))
            (when (and class (re-search-forward my-jvm-test--method-re
                                                (save-excursion (forward-line 8) (point)) t))
              (let ((name (or (match-string-no-properties 1) (match-string-no-properties 2)
                              (match-string-no-properties 3)))
                    ;; a test ends at its closing brace, when it has a block body
                    (end (save-excursion
                           (condition-case nil
                               (if (search-forward "{" (line-end-position 3) t)
                                   (progn (backward-char) (forward-sexp) (point))
                                 (line-end-position))
                             (error (point))))))
                (push (list pos class name end) tests))))))
      ;; a class without any @Test is a helper, not a test class
      (let ((all (nreverse tests)))
        (seq-filter (lambda (x) (or (nth 2 x)
                                    (seq-some (lambda (y) (and (nth 2 y) (equal (nth 1 x) (nth 1 y)))) all)))
                    all)))))

(defun my-jvm-test--run (class method)
  "Run CLASS, or only its METHOD, with Gradle."
  (save-some-buffers (not compilation-ask-about-save)
                     (lambda () (derived-mode-p 'java-mode 'kotlin-mode)))
  (let* ((root (file-truename (or (locate-dominating-file buffer-file-name "gradlew")
                                  (user-error "No gradlew above this file"))))
         (moddir (file-truename (substring buffer-file-name 0 (string-match "/src/test/" buffer-file-name))))
         (module (replace-regexp-in-string "/" ":" (file-relative-name moddir root)))
         (pkg (save-excursion
                (goto-char (point-min))
                (and (re-search-forward "^package +\\([[:alnum:]_.]+\\)" nil t)
                     (match-string-no-properties 1))))
         (filter (mapconcat #'identity (delq nil (list pkg class method)) ".")))
    (setq my-jvm-test--last
          (list root
                ;; --rerun: Gradle would skip a test whose inputs are unchanged.
                ;; idle timeout: give the Gradle daemon's RAM back after 3 minutes.
                (format "./gradlew -I %s :%s:testDebugUnitTest --tests %s --rerun --console=plain -Dorg.gradle.daemon.idletimeout=180000"
                        (shell-quote-argument my-jvm-test--init) module (shell-quote-argument filter))))
    (my-jvm-test-repeat)))

(defun my-jvm-test-repeat ()
  "Run the last JVM test again."
  (interactive)
  (unless my-jvm-test--last (user-error "No JVM test run yet"))
  (let ((default-directory (car my-jvm-test--last))
        (compile-command nil)           ; leave M-x compile's command alone
        (compilation-buffer-name-function (lambda (_) "*jvm-test*")))
    (compilation-start (cadr my-jvm-test--last) 'my-jvm-test-mode)))

(defun my-jvm-test--frame-file ()
  "Source file of the stack frame just matched, or its bare name if not in the project."
  (let* ((dir (replace-regexp-in-string "[.]" "/" (substring (match-string 1) 0 -1)))
         (name (match-string 2)))
    (or (save-match-data
          (seq-some (lambda (lang)
                      (car (file-expand-wildcards
                            (format "%s*/src/*/%s/%s/%s" default-directory lang dir name) t)))
                    '("java" "kotlin")))
        name)))

(define-compilation-mode my-jvm-test-mode "JVM-Test"
  "Output of a Gradle test run, with links in stack traces and compiler errors."
  (setq-local compilation-scroll-output t)
  (setq-local compilation-error-regexp-alist
              '(("^e: file://\\([^:\n]+\\):\\([0-9]+\\):\\([0-9]+\\)" 1 2 3)
                ("^\\(/[^:\n]+[.]java\\):\\([0-9]+\\): error" 1 2)))
  ;; at com.example.Foo.bar(Foo.java:12), only for the project's own code
  (when my-jvm-test-packages
    (push (list (concat "^[ \t]+at \\(?:[^ \n]*//?\\)?\\(" (regexp-opt my-jvm-test-packages)
                        "[.]\\(?:[[:alnum:]_]+[.]\\)*\\)[^.( \n]+[.][^.( \n]+(\\([^:()\n]+[.]\\(?:java\\|kt\\)\\):\\([0-9]+\\))")
                #'my-jvm-test--frame-file 3)
          compilation-error-regexp-alist))
  (setq-local compilation-mode-font-lock-keywords
              (append '((" PASSED$\\|^RESULT SUCCESS.*\\|^BUILD SUCCESSFUL.*" . 'success)
                        (" FAILED$\\|^RESULT FAILURE.*\\|^BUILD FAILED.*" . 'error)
                        (" SKIPPED$" . 'warning))
                      compilation-mode-font-lock-keywords)))

(defun my-jvm-test-at-point ()
  "Run the test at point, or the class when point is in none."
  (interactive)
  (unless (my-jvm-test--unit-file-p) (user-error "Not a src/test Java/Kotlin file"))
  (let* ((tests (or (my-jvm-test--tests) (user-error "No @Test in this file")))
         (here (or (seq-find (lambda (x) (and (nth 2 x) (<= (car x) (point) (nth 3 x)))) tests)
                   (car (last (seq-filter (lambda (x) (and (null (nth 2 x)) (<= (car x) (point)))) tests)))
                   (car tests))))
    (my-jvm-test--run (nth 1 here) (nth 2 here))))

(defun my-jvm-test-click (event)
  "Run the test whose run line was clicked."
  (interactive "e")
  (let* ((posn (event-start event)) (str (posn-string posn))
         (x (get-text-property (cdr str) 'my-jvm-test (car str))))
    (with-selected-window (posn-window posn)
      (my-jvm-test--run (nth 1 x) (nth 2 x)))))
(defvar my-jvm-test--map
  (let ((map (make-sparse-keymap))) (define-key map [mouse-1] #'my-jvm-test-click) map))

(defun my-jvm-test--show ()
  "Draw the run lines."
  (when (my-jvm-test--unit-file-p)
    (remove-overlays (point-min) (point-max) 'my-jvm-test t)
    (dolist (x (my-jvm-test--tests))
      (let ((o (make-overlay (car x) (car x))))
        (overlay-put o 'my-jvm-test t)
        (overlay-put o 'before-string
                     (concat (save-excursion (goto-char (car x)) (make-string (current-indentation) ?\s))
                             (propertize (if (nth 2 x) "▶ Run test" "▶ Run all tests in class")
                                         'face 'link 'mouse-face 'highlight
                                         'keymap my-jvm-test--map 'my-jvm-test x)
                             "\n"))))))

(defun my-jvm-test-setup ()
  (when (my-jvm-test--unit-file-p)
    (local-set-key (kbd "C-c t") #'my-jvm-test-at-point)
    (local-set-key (kbd "C-c T") #'my-jvm-test-repeat)
    (my-jvm-test--show)
    (add-hook 'after-save-hook #'my-jvm-test--show nil t)))
(add-hook 'java-mode-hook #'my-jvm-test-setup)
(add-hook 'kotlin-mode-hook #'my-jvm-test-setup)
(custom-set-variables
 ;; custom-set-variables was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(custom-enabled-themes '(shaman))
 '(custom-safe-themes
   '("41100b6e7f88e41cc81940dc54607636525bbf74f8e580ee7ab99486e186d921"
     default))
 '(package-selected-packages nil)
 '(package-vc-selected-packages
   '((claude-code :url "https://github.com/stevemolitor/claude-code.el"))))


(custom-set-faces
 ;; custom-set-faces was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 )

(use-package claude-code
  :ensure t
  :vc (:url "https://github.com/stevemolitor/claude-code.el" :rev :newest)
  :config
  (claude-code-mode)
  :bind-keymap ("C-c c" . claude-code-command-map))
