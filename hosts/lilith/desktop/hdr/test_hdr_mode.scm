(use-modules (hdr_mode)
             (ice-9 ftw)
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

(define (with-state proc)
  (let ((dir (mkdtemp (string-append (or (getenv "TMPDIR") "/tmp") "/hdr-test-XXXXXX"))))
    (dynamic-wind
      (lambda () #f)
      (lambda () (proc (string-append dir "/hyprland/hdr")))
      (lambda () (delete-tree dir)))))

(test-begin "hdr-mode")

(test-assert "toggles and skips noop reloads"
  (with-state
    (lambda (state)
      (let* ((reloads 0)
             (reload (lambda ()
                       (set! reloads (+ reloads 1))
                       #t))
             (r1 (apply-action! #:state-file state #:action "status" #:reload-fn reload))
             (r2 (apply-action! #:state-file state #:action "off" #:reload-fn reload))
             (c2 reloads)
             (r3 (apply-action! #:state-file state #:action "on" #:reload-fn reload))
             (c3 reloads)
             (r4 (apply-action! #:state-file state #:action "status" #:reload-fn reload))
             (r5 (apply-action! #:state-file state #:action "on" #:reload-fn reload))
             (c5 reloads)
             (r6 (apply-action! #:state-file state #:action "toggle" #:reload-fn reload))
             (c6 reloads)
             (r7 (apply-action! #:state-file state #:action "status" #:reload-fn reload)))
        (and (equal? '((out . "off") (exit . 0)) r1)
             (equal? '((exit . 0)) r2)
             (= 0 c2)
             (equal? '((exit . 0)) r3)
             (= 1 c3)
             (equal? '((out . "on") (exit . 0)) r4)
             (equal? '((exit . 0)) r5)
             (= 1 c5)
             (equal? '((exit . 0)) r6)
             (= 2 c6)
             (equal? '((out . "off") (exit . 0)) r7))))))

(test-assert "rolls back state if reload fails"
  (with-state
    (lambda (state)
      (let ((res (apply-action! #:state-file state
                                #:action "on"
                                #:reload-fn (lambda () #f))))
        (and (= 1 (assq-ref res 'exit))
             (not (file-exists? state)))))))

(let ((failures (test-runner-fail-count (test-runner-current))))
  (test-end "hdr-mode")
  (when (> failures 0)
    (exit 1)))
