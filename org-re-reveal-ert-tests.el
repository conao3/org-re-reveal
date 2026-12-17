;;; org-re-reveal-ert-tests.el --- Export tests with bundled Org  -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:
;; Check presentation features without snapshotting Org's generated markup.
;; This suite does not evaluate source blocks or load reveal.js in a browser.

;;; Code:

(require 'ert)
(require 'widget)
(require 'wid-edit)
(require 'ox-re-reveal)

(defconst org-re-reveal-ert--fixture-directory
  (expand-file-name "test-cases" (file-name-directory load-file-name))
  "Directory containing the checked-in export test documents.")

(defun org-re-reveal-ert--export (source &optional client)
  "Export Org SOURCE, optionally as a multiplex CLIENT, without Babel."
  (let ((org-export-use-babel nil)
        (org-export-allow-bind-keywords nil)
        (org-re-reveal-client-multiplex client)
        (org-re-reveal-no-htmlize-src t)
        (org-html-htmlize-output-type nil))
    (org-export-string-as source 're-reveal)))

(defun org-re-reveal-ert--check-fixture (name &rest markers)
  "Check that exported fixture NAME contains each literal string in MARKERS."
  (let* ((source (with-temp-buffer
                   (insert-file-contents
                    (expand-file-name (format "test-%s.org" name)
                                      org-re-reveal-ert--fixture-directory))
                   (buffer-string)))
         (html (org-re-reveal-ert--export source)))
    (dolist (marker markers)
      (should (string-match-p (regexp-quote marker) html)))
    html))

(ert-deftest org-re-reveal-ert-title-slide-custom-type ()
  (let ((type (widget-convert
               (get 'org-re-reveal-title-slide 'custom-type))))
    (should (eq (default-value 'org-re-reveal-title-slide) 'auto))
    (should (widget-apply type :match 'auto))
    (should (widget-apply type :match nil))
    (should (widget-apply type :match "<h1>%t</h1>"))
    (should-not (widget-apply type :match '(quote auto)))))

(ert-deftest org-re-reveal-ert-title-slide-export ()
  (org-re-reveal-ert--check-fixture
   "title-slide" "<section id=\"sec-title-slide\">"
   "<h1>Different title slide</h1><h2>With a subtitle</h2>")
  (let ((org-re-reveal-title-slide nil))
    (should-not
     (string-match-p "sec-title-slide"
                     (org-re-reveal-ert--export
                      "#+TITLE: No title slide\n* First slide\n")))))

(ert-deftest org-re-reveal-ert-extra-scripts ()
  (org-re-reveal-ert--check-fixture
   "extra-scripts" "<script src=\"reveal.js/lib/js/head.min.js\"></script>"
   "<script>console.log(\"Empty script.\")</script>"))

(ert-deftest org-re-reveal-ert-extra-options ()
  (org-re-reveal-ert--check-fixture
   "options" "controlsTutorial: false, controlsLayout: 'edges'," "width: 1400,"
   "height: 1000,"))

(ert-deftest org-re-reveal-ert-highlight-plugin ()
  (org-re-reveal-ert--check-fixture
   "highlightjs" "plugin/highlight/highlight.js" "hljs.initHighlightingOnLoad"
   "<code class=\" python\""))

(ert-deftest org-re-reveal-ert-klipse ()
  (org-re-reveal-ert--check-fixture
   "klipsify" "class=\"language-klipse-html\" roll-in"
   "class=\"language-klipse-sql\"" "window.klipse_settings"))

(ert-deftest org-re-reveal-ert-klipse-language-selection ()
  (let ((html (org-re-reveal-ert--check-fixture
               "klipsify-python" "class=\"language-klipse-python\""
               "plugin/klipse/klipse_plugin.js")))
    (should-not (string-match-p "language-klipse-clojure" html))))

(ert-deftest org-re-reveal-ert-multiplex ()
  (let* ((source (concat "#+OPTIONS: toc:nil\n"
                         "#+REVEAL_PLUGINS: (multiplex)\n"
                         "#+REVEAL_MULTIPLEX_ID: synthetic-id\n"
                         "#+REVEAL_MULTIPLEX_SECRET: synthetic-secret\n"
                         "#+REVEAL_MULTIPLEX_URL: https://example.invalid\n"
                         "* A slide\n"))
         (host (org-re-reveal-ert--export source))
         (client (org-re-reveal-ert--export source t)))
    (should (string-match-p "plugin/multiplex/master.js" host))
    (should (string-match-p "id: 'synthetic-id'" host))
    (should (string-match-p "secret: 'synthetic-secret'" host))
    (should (string-match-p "plugin/multiplex/client.js" client))
    (should (string-match-p "secret: null" client))
    (should-not (string-match-p "synthetic-secret" client))))

(ert-deftest org-re-reveal-ert-noslide ()
  (let ((html (org-re-reveal-ert--check-fixture
               "noslide" "<section id=\"slide-1\">" "A subheading")))
    (should-not (string-match-p "<section id=\"slide-1-1\"" html))))

(ert-deftest org-re-reveal-ert-reveal-toc ()
  (org-re-reveal-ert--check-fixture
   "reveal-toc" "Table of Contents" "href=\"#/slide-1\""
   "href=\"#/slide-2\""))

(ert-deftest org-re-reveal-ert-slide-numbers ()
  (org-re-reveal-ert--check-fixture
   "slide-numbers" "slideNumber: 'c'," "id=\"slide-1-1-1\""
   "id=\"slide-section-2.1\""))

(ert-deftest org-re-reveal-ert-slide-numbers-org-toc ()
  (org-re-reveal-ert--check-fixture
   "slide-numbers-toc" "id=\"table-of-contents-section\""
   "href=\"#/slide-1-1-1\"" "href=\"#/slide-section-2.2\""))

(ert-deftest org-re-reveal-ert-slide-numbers-reveal-toc ()
  (org-re-reveal-ert--check-fixture
   "slide-numbers-reveal-toc" "Table of Contents"
   "href=\"#/slide-1-1-1\"" "href=\"#/slide-section-2.2\""))

(ert-deftest org-re-reveal-ert-split ()
  (org-re-reveal-ert--check-fixture
   "split" "data-background-transition=\"slide\""
   "<section data-background=\"#543210\">"
   "<section id=\"slide-3\" data-background=\"#543210\">"))

(ert-deftest org-re-reveal-ert-list-fragments ()
  (let ((html (org-re-reveal-ert--export
               (concat "#+OPTIONS: toc:nil\n* A slide\n"
                       "#+ATTR_REVEAL: :frag (fade-in grow) :frag_idx (1 2 3)"
                       " :audio (\"a.ogg\" \"b.ogg\" \"c.ogg\")\n"
                       "- alpha\n- beta\n- gamma\n"
                       "#+ATTR_REVEAL: :frag (highlight-red)\n"
                       "1. delta\n2. epsilon\n"))))
    (with-temp-buffer
      (insert html)
      (goto-char (point-min))
      (should (= 1 (how-many "class=\"fragment fade-in\"")))
      (should (= 2 (how-many "class=\"fragment grow\"")))
      (should (= 2 (how-many "class=\"fragment highlight-red\"")))
      (should (= 1 (how-many "data-fragment-index=\"3\"")))
      (should (= 1 (how-many "data-audio-src=\"c.ogg\""))))))

(provide 'org-re-reveal-ert-tests)
;;; org-re-reveal-ert-tests.el ends here
