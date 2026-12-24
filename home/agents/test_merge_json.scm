(use-modules (ice-9 ftw)
             (ice-9 textual-ports)
             (json)
             (merge_json)
             (srfi srfi-64))

(define (delete-tree path)
  (when (file-exists? path)
    (nftw path
          (lambda (filename _statinfo flag _base _level)
            (if (eq? flag 'directory-processed)
                (rmdir filename)
                (delete-file filename))
            #t)
          'depth)))

(define (with-temp-dir proc)
  (let ((dir (mkdtemp (string-append (or (getenv "TMPDIR") "/tmp") "/merge-json-test-XXXXXX"))))
    (dynamic-wind
      (lambda () #f)
      (lambda () (proc dir))
      (lambda () (delete-tree dir)))))

(define (read-json file)
  (json-string->scm (call-with-input-file file get-string-all)))

(test-begin "merge-json")

(test-assert "creates missing file with 0600 perms"
  (with-temp-dir
    (lambda (dir)
      (let ((target (string-append dir "/sub/settings.json")))
        (and (eq? #t (merge-file! #:file target
                                  #:settings '(("update" . "disable"))
                                  #:delete-paths '()))
             (json-equal? '(("update" . "disable")) (read-json target))
             (= #o600 (stat:perms (stat target))))))))

(test-assert "deep merges, preserves user keys, and deletes nested paths"
  (with-temp-dir
    (lambda (dir)
      (let ((target (string-append dir "/settings.json")))
        (call-with-output-file target
          (lambda (port)
            (display
             (scm->json-string
              '(("theme" . "dark")
                ("autoupdate" . #t)
                ("providerInstances" .
                 (("pi" . (("driver" . "pi")))
                  ("opencode" . (("driver" . "opencode") ("custom" . 42)))))))
             port)))
        (merge-file!
         #:file target
         #:settings '(("enableProviderUpdateChecks" . #f)
                      ("providerInstances" .
                       (("opencode" .
                         (("enabled" . #t)
                          ("config" . (("binaryPath" . "opencode2"))))))))
         #:delete-paths '(("autoupdate") ("providerInstances" "pi")))
        (json-equal?
         '(("theme" . "dark")
           ("enableProviderUpdateChecks" . #f)
           ("providerInstances" .
            (("opencode" .
              (("driver" . "opencode")
               ("custom" . 42)
               ("enabled" . #t)
               ("config" . (("binaryPath" . "opencode2"))))))))
         (read-json target))))))

(test-assert "skips write when unchanged"
  (with-temp-dir
    (lambda (dir)
      (let ((target (string-append dir "/settings.json")))
        (merge-file! #:file target #:settings '(("a" . 1)) #:delete-paths '())
        (eq? #f (merge-file! #:file target #:settings '(("a" . 1)) #:delete-paths '()))))))

(test-assert "handles JSONC comments"
  (with-temp-dir
    (lambda (dir)
      (let ((target (string-append dir "/opencode.json")))
        (call-with-output-file target
          (lambda (port)
            (display "// leading comment\n{\n  /* block */ \"url\": \"https://example.com//keep\",\n  \"autoupdate\": false\n}\n"
                     port)))
        (merge-file! #:file target
                     #:settings '(("update" . "disable"))
                     #:delete-paths '(("autoupdate")))
        (json-equal? '(("url" . "https://example.com//keep") ("update" . "disable"))
                     (read-json target))))))

(test-error "rejects invalid JSON"
  #t
  (with-temp-dir
    (lambda (dir)
      (let ((target (string-append dir "/bad.json")))
        (call-with-output-file target
          (lambda (port) (display "{not valid json" port)))
        (merge-file! #:file target #:settings '(("a" . 1)) #:delete-paths '())))))

(let ((failures (test-runner-fail-count (test-runner-current))))
  (test-end "merge-json")
  (when (> failures 0)
    (exit 1)))
