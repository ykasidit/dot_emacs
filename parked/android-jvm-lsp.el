;; Android Java/Kotlin: jdtls for .java, JetBrains kotlin-lsp for .kt, without Gradle.
;; bin/android-lsp starts them; rerun bin/android-lsp-workspace after dependency changes.
(defvar my-android-lsp
  (expand-file-name "parked/android-lsp" (file-name-directory (file-truename "~/.emacs"))))

(defun my-android-lsp-maybe ()
  "Start LSP in Java/Kotlin files of a Gradle project."
  (when (and buffer-file-name
             (or (locate-dominating-file buffer-file-name "settings.gradle")
                 (locate-dominating-file buffer-file-name "settings.gradle.kts")))
    ;; navigation-grade project model: diagnostics would be noise; watching 10k files is slow
    (setq-local lsp-diagnostics-provider :none
                lsp-enable-file-watchers nil
                lsp-response-timeout 90) ; first find-refs on a common class is slow
    (lsp-deferred)))
(add-hook 'java-mode-hook #'my-android-lsp-maybe)
(add-hook 'kotlin-mode-hook #'my-android-lsp-maybe)
(add-to-list 'lsp-language-id-configuration '(kotlin-mode . "kotlin"))

(defun my-android-lsp--virtual-file (uri fetch)
  "Cache what FETCH returns for library class URI in a file, and return its name."
  (let* ((base (car (last (split-string (car (split-string uri "[?]")) "/" t))))
         (file (expand-file-name
                (concat (md5 uri) "/" (file-name-sans-extension base) ".java")
                "~/.cache/android-lsp-classes")))
    (unless (file-readable-p file)
      (make-directory (file-name-directory file) t)
      (with-temp-file file (insert (or (funcall fetch) ""))))
    file))

(lsp-register-client
 (make-lsp-client
  :new-connection (lsp-stdio-connection (lambda () (list my-android-lsp "java")))
  :major-modes '(java-mode)
  :server-id 'android-jdtls
  :notification-handlers (lsp-ht ("language/status" #'ignore)
                                 ("language/eventNotification" #'ignore)
                                 ("language/progressReport" #'ignore))
  :initialization-options
  (lambda ()
    '(:settings (:java (:autobuild (:enabled :json-false)
                        :import (:gradle (:enabled :json-false) :maven (:enabled :json-false))))
      :extendedClientCapabilities (:classFileContentsSupport t)))
  :uri-handlers
  (lsp-ht ("jdt" (lambda (uri)
                   (my-android-lsp--virtual-file
                    uri (lambda () (with-lsp-workspace (lsp-find-workspace 'android-jdtls nil)
                                      (lsp-send-request (lsp--make-request "java/classFileContents"
                                                                           (list :uri uri)))))))))))

(lsp-register-client
 (make-lsp-client
  :new-connection (lsp-stdio-connection (lambda () (list my-android-lsp "kotlin")))
  :major-modes '(kotlin-mode)
  :priority 1
  :server-id 'android-kotlin
  :notification-handlers (lsp-ht ("intellij/workspaceImportStatus" #'ignore)
                                 ("intellij/workspaceImportState" #'ignore)
                                 ("intellij/importLog" #'ignore)
                                 ("intellij/ready-for-test" #'ignore))
  :uri-handlers
  (let ((f (lambda (uri)
             (my-android-lsp--virtual-file
              uri (lambda ()
                    (lsp-get (with-lsp-workspace (lsp-find-workspace 'android-kotlin nil)
                               (lsp-send-request
                                (lsp--make-request "workspace/executeCommand"
                                                   (list :command "decompile" :arguments (vector uri)))))
                             :code))))))
    (lsp-ht ("jar" f) ("jrt" f)))))

(defun my-kotlin-text-refs ()
  "Search .kt files of the project for the word at point.
Fills the one gap above: jdtls can't see Kotlin uses of a Java symbol."
  (interactive)
  (counsel-rg (thing-at-point 'symbol t)
              (or (lsp-workspace-root) default-directory) "-tkotlin"))
(global-set-key (kbd "C-c k") 'my-kotlin-text-refs)
