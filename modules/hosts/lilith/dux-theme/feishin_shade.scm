(define-module (feishin_shade)
  #:use-module (ice-9 format)
  #:use-module (json)
  #:use-module (rnrs bytevectors)
  #:use-module (rnrs io ports)
  #:use-module (srfi srfi-1)
  #:export (nearest-shade
            transform-theme
            main))

;; Feishin 1.17's ten-step Mantine primary palette lightness ramp.
(define %ramp #(0.96 0.907 0.805 0.697 0.605 0.547 0.518 0.445 0.395 0.34))

(define (nearest-shade lightness-pct)
  (let* ((pct (if (number? lightness-pct)
                  (exact->inexact lightness-pct)
                  (let ((parsed (string->number (format #f "~a" lightness-pct))))
                    (unless parsed
                      (error (format #f "Invalid lightness value: ~a" lightness-pct)))
                    (exact->inexact parsed))))
         (target (/ pct 100.0))
         (n (vector-length %ramp)))
    (let loop ((i 1)
               (best-idx 0)
               (best-dist (abs (- (vector-ref %ramp 0) target))))
      (if (= i n)
          best-idx
          (let ((dist (abs (- (vector-ref %ramp i) target))))
            (if (< dist best-dist)
                (loop (+ i 1) i dist)
                (loop (+ i 1) best-idx best-dist)))))))

(define (json-object? x)
  (or (null? x)
      (and (pair? x)
           (every (lambda (entry)
                    (and (pair? entry)
                         (string? (car entry))))
                  x))))

(define (alist-set alist key val)
  (if (assoc key alist)
      (map (lambda (entry)
             (if (equal? (car entry) key)
                 (cons key val)
                 entry))
           alist)
      (append alist (list (cons key val)))))

(define (transform-theme data)
  (let ((override (assoc-ref data "mantineOverride")))
    (if (json-object? override)
        (let ((shades (assoc-ref override "primaryShade")))
          (if (json-object? shades)
              (let ((mapped (map (lambda (entry)
                                   (cons (car entry) (nearest-shade (cdr entry))))
                                 shades)))
                (alist-set data
                           "mantineOverride"
                           (alist-set override "primaryShade" mapped)))
              data))
        data)))

(define (write-atomic! target-path content)
  (let* ((parent (dirname target-path))
         (tmp-port (mkstemp (string-append parent "/.dux-XXXXXX")))
         (tmp-path (port-filename tmp-port)))
    (catch #t
      (lambda ()
        (put-bytevector tmp-port (string->utf8 content))
        (force-output tmp-port)
        (fsync tmp-port)
        (close-port tmp-port)
        (chmod tmp-path #o644)
        (rename-file tmp-path target-path))
      (lambda args
        (unless (port-closed? tmp-port)
          (close-port tmp-port))
        (when (file-exists? tmp-path)
          (delete-file tmp-path))
        (apply throw args)))))

(define (format-error key args)
  (cond
   ((and (pair? args) (pair? (cdr args)) (pair? (cddr args))
         (string? (cadr args)) (list? (caddr args)))
    (apply format #f (cadr args) (caddr args)))
   ((and (pair? args) (null? (cdr args)))
    (format #f "~a" (car args)))
   (else
    (format #f "~a: ~s" key args))))

(define (main argv)
  (let ((args (cdr argv)))
    (when (or (not (= (length args) 1))
              (string-null? (string-trim-both (car args))))
      (display "usage: feishin-primary-shade THEME_JSON\n"
               (current-error-port))
      (exit 2))
    (catch #t
      (lambda ()
        (let* ((theme-file (car args))
               (data (json-string->scm (call-with-input-file theme-file get-string-all)))
               (updated (transform-theme data)))
          (write-atomic! theme-file
                         (string-append (scm->json-string updated #:pretty #t) "\n"))))
      (lambda (key . err-args)
        (format (current-error-port)
                "feishin-primary-shade: ~a~%"
                (format-error key err-args))
        (exit 1)))))
