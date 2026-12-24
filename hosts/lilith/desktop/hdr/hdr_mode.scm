(define-module (hdr_mode)
  #:export (apply-action!
            main))

(define (mkdir-p dir)
  (unless (or (string-null? dir)
              (string=? dir "/")
              (string=? dir ".")
              (file-exists? dir))
    (mkdir-p (dirname dir))
    (catch 'system-error
      (lambda () (mkdir dir))
      (lambda args
        (unless (= (system-error-errno args) EEXIST)
          (apply throw args))))))

(define (write-state! state-file enabled?)
  (if enabled?
      (begin
        (mkdir-p (dirname state-file))
        (unless (file-exists? state-file)
          (close-port (open-file state-file "a"))))
      (when (file-exists? state-file)
        (delete-file state-file))))

(define (default-reload!)
  (let ((st (system* "hyprctl" "reload")))
    (and (eqv? 0 (status:exit-val st))
         (not (status:term-sig st)))))

(define* (apply-action! #:key state-file action (reload-fn default-reload!))
  (let ((currently-on? (file-exists? state-file)))
    (cond
     ((string=? action "status")
      `((out . ,(if currently-on? "on" "off"))
        (exit . 0)))
     ((or (string=? action "on")
          (string=? action "off")
          (string=? action "toggle"))
      (let ((target-on?
             (cond
              ((string=? action "on") #t)
              ((string=? action "off") #f)
              (else (not currently-on?)))))
        (if (eq? target-on? currently-on?)
            '((exit . 0))
            (begin
              (write-state! state-file target-on?)
              (if (reload-fn)
                  '((exit . 0))
                  (begin
                    ;; Roll back the state file so status and Hyprland never drift.
                    (write-state! state-file currently-on?)
                    '((err . "hdr-mode: hyprctl reload failed; restored previous state")
                      (exit . 1))))))))
     (else
      '((err . "usage: hdr-mode [status|on|off|toggle]")
        (exit . 2))))))

(define (main argv)
  (let ((args (cdr argv)))
    (when (> (length args) 1)
      (display "usage: hdr-mode [status|on|off|toggle]\n" (current-error-port))
      (exit 2))
    (let ((state-file (getenv "HDR_STATE_FILE")))
      (when (or (not state-file) (string-null? (string-trim-both state-file)))
        (display "hdr-mode: HDR_STATE_FILE is not set\n" (current-error-port))
        (exit 2))
      (let* ((action (if (null? args) "status" (car args)))
             (res (apply-action! #:state-file state-file #:action action))
             (out (assq-ref res 'out))
             (err (assq-ref res 'err))
             (code (assq-ref res 'exit)))
        (when out
          (display out)
          (newline))
        (when err
          (display err (current-error-port))
          (newline (current-error-port)))
        (exit code)))))
