(define-module (merge_json)
  #:use-module (ice-9 format)
  #:use-module (json)
  #:use-module (rnrs bytevectors)
  #:use-module (rnrs io ports)
  #:use-module (srfi srfi-1)
  #:export (strip-jsonc-comments
            json-object?
            json-equal?
            deep-merge
            dissoc-path
            apply-changes
            write-atomic!
            merge-file!
            parse-args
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

(define (strip-jsonc-comments s)
  "Strip // and /* */ comments outside string literals so JSONC configs parse."
  (let ((n (string-length s)))
    (call-with-output-string
      (lambda (out)
        (let loop ((i 0) (in-str #f) (esc #f))
          (when (< i n)
            (let ((c (string-ref s i))
                  (nxt (and (< (+ i 1) n) (string-ref s (+ i 1)))))
              (cond
               (in-str
                (display c out)
                (loop (+ i 1)
                      (if esc #t (not (char=? c #\")))
                      (and (not esc) (char=? c #\\))))
               ((char=? c #\")
                (display c out)
                (loop (+ i 1) #t #f))
               ((and (char=? c #\/) (eqv? nxt #\/))
                (let ((nl (string-index s #\newline (+ i 2))))
                  (when nl
                    (loop nl #f #f))))
               ((and (char=? c #\/) (eqv? nxt #\*))
                (let ((end (string-contains s "*/" (+ i 2))))
                  (unless end
                    (error "Unterminated block comment in JSONC"))
                  (loop (+ end 2) #f #f)))
               (else
                (display c out)
                (loop (+ i 1) #f #f))))))))))

(define (json-object? x)
  (or (null? x)
      (and (pair? x)
           (every (lambda (entry)
                    (and (pair? entry)
                         (string? (car entry))))
                  x))))

(define (json-equal? a b)
  (cond
   ((and (json-object? a) (json-object? b))
    (and (= (length a) (length b))
         (every (lambda (entry)
                  (let ((other (assoc (car entry) b)))
                    (and other (json-equal? (cdr entry) (cdr other)))))
                a)))
   ((and (vector? a) (vector? b))
    (and (= (vector-length a) (vector-length b))
         (let loop ((i 0))
           (or (= i (vector-length a))
               (and (json-equal? (vector-ref a i) (vector-ref b i))
                    (loop (+ i 1)))))))
   (else (equal? a b))))

(define (alist-set alist key val)
  (if (assoc key alist)
      (map (lambda (entry)
             (if (equal? (car entry) key)
                 (cons key val)
                 entry))
           alist)
      (append alist (list (cons key val)))))

(define (deep-merge base extra)
  "Recursively merge JSON object alists; non-object values in extra replace base."
  (if (and (json-object? base) (json-object? extra))
      (fold (lambda (entry acc)
              (let* ((k (car entry))
                     (v (cdr entry))
                     (existing (assoc k acc)))
                (alist-set acc k
                           (if existing
                               (deep-merge (cdr existing) v)
                               v))))
            base
            extra)
      extra))

(define (dissoc-path obj ks)
  "Remove a nested key path (list of string keys) from JSON object obj if present."
  (cond
   ((or (not (json-object? obj)) (null? ks)) obj)
   ((null? (cdr ks))
    (remove (lambda (entry) (equal? (car entry) (car ks))) obj))
   (else
    (let* ((k (car ks))
           (existing (assoc k obj)))
      (if (and existing (json-object? (cdr existing)))
          (alist-set obj k (dissoc-path (cdr existing) (cdr ks)))
          obj)))))

(define (apply-changes original settings delete-paths)
  (let ((cleaned (fold (lambda (path acc) (dissoc-path acc path))
                       original
                       delete-paths)))
    (deep-merge cleaned settings)))

(define (parse-json-strict s)
  (call-with-input-string s
    (lambda (port)
      (let ((val (json->scm port)))
        (let loop ()
          (let ((ch (read-char port)))
            (cond
             ((eof-object? ch) val)
             ((char-whitespace? ch) (loop))
             (else (error "Trailing content after JSON value")))))))))

(define (write-atomic! target-path content)
  (let ((parent (dirname target-path)))
    (mkdir-p parent)
    (let* ((tmp-port (mkstemp (string-append parent "/." (basename target-path) "-XXXXXX")))
           (tmp-path (port-filename tmp-port)))
      (catch #t
        (lambda ()
          (put-bytevector tmp-port (string->utf8 content))
          (force-output tmp-port)
          (fsync tmp-port)
          (close-port tmp-port)
          (chmod tmp-path #o600)
          (rename-file tmp-path target-path))
        (lambda args
          (unless (port-closed? tmp-port)
            (close-port tmp-port))
          (when (file-exists? tmp-path)
            (delete-file tmp-path))
          (apply throw args))))))

(define* (merge-file! #:key file settings (delete-paths '()))
  (let* ((parent (dirname file))
         (lock-path (string-append parent "/." (basename file) ".lock")))
    (mkdir-p parent)
    (let ((lock-port (open-file lock-path "a")))
      (dynamic-wind
        (lambda () (flock lock-port LOCK_EX))
        (lambda ()
          (let* ((existed? (file-exists? file))
                 (raw (if existed?
                          (string-trim-both (call-with-input-file file get-string-all))
                          ""))
                 (original (if (string-null? raw)
                               '()
                               (let ((parsed (parse-json-strict (strip-jsonc-comments raw))))
                                 (if (json-object? parsed)
                                     parsed
                                     (error (string-append file " must contain a JSON object"))))))
                 (updated (apply-changes original settings delete-paths)))
            (if (or (not existed?) (not (json-equal? updated original)))
                (begin
                  (write-atomic! file (string-append (scm->json-string updated #:pretty #t) "\n"))
                  #t)
                #f)))
        (lambda ()
          (close-port lock-port))))))

(define (parse-args args)
  (let loop ((xs args) (file #f) (settings #f) (delete-paths '()))
    (cond
     ((null? xs)
      (list (cons 'file file)
            (cons 'settings settings)
            (cons 'delete-paths (reverse delete-paths))))
     ((null? (cdr xs))
      (error (string-append "Missing value for argument: " (car xs))))
     (else
      (let ((flag (car xs))
            (val (cadr xs))
            (more (cddr xs)))
        (cond
         ((string=? flag "--file")
          (loop more val settings delete-paths))
         ((string=? flag "--settings")
          (loop more file (parse-json-strict val) delete-paths))
         ((string=? flag "--delete")
          (loop more file settings (cons (string-split val #\.) delete-paths)))
         (else
          (error (string-append "Unknown argument: " flag)))))))))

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
  (catch #t
    (lambda ()
      (let* ((opts (parse-args (cdr argv)))
             (file (assq-ref opts 'file))
             (settings (assq-ref opts 'settings))
             (delete-paths (assq-ref opts 'delete-paths)))
        (unless (and file settings (json-object? settings))
          (display "usage: merge-json --file PATH --settings JSON [--delete key.path ...]\n"
                   (current-error-port))
          (exit 2))
        (merge-file! #:file file #:settings settings #:delete-paths delete-paths)))
    (lambda (key . args)
      (format (current-error-port) "merge-json: ~a~%" (format-error key args))
      (exit 1))))
