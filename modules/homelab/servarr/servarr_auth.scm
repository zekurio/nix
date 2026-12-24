;;; Provision the shared admin user in a Servarr SQLite database.
;;;
;;; Servarr stores Web UI users in SQLite rather than its environment-backed
;;; host settings. Match UserService's PBKDF2-HMAC-SHA512 parameters and
;;; tolerate brief startup/migration locks while the service boots.

(define-module (servarr_auth)
  #:use-module (gcrypt base64)
  #:use-module (gcrypt hash)
  #:use-module (gcrypt package-config)
  #:use-module (gcrypt random)
  #:use-module (ice-9 format)
  #:use-module (rnrs bytevectors)
  #:use-module (rnrs io ports)
  #:use-module (sqlite3)
  #:use-module (system foreign)
  #:export (pbkdf2-hmac-sha512
            wait-for-users-table
            provision!
            main))

;; GCRY_KDF_PBKDF2 from <gcrypt.h>.
(define %gcry-kdf-pbkdf2 34)

(define %gcry-kdf-derive
  (pointer->procedure
   uint32
   (dynamic-func "gcry_kdf_derive" (dynamic-link %libgcrypt))
   (list '* size_t int int '* size_t unsigned-long size_t '*)))

(define (pbkdf2-hmac-sha512 password salt iterations keysize)
  (let* ((out (make-bytevector keysize 0))
         (err (%gcry-kdf-derive (bytevector->pointer password)
                                (bytevector-length password)
                                %gcry-kdf-pbkdf2
                                (lookup-hash-algorithm 'sha512)
                                (bytevector->pointer salt)
                                (bytevector-length salt)
                                iterations
                                keysize
                                (bytevector->pointer out))))
    (unless (zero? err)
      (error "gcry_kdf_derive failed" err))
    out))

(define (constant-time=? a b)
  (let* ((ba (string->utf8 a))
         (bb (string->utf8 b))
         (len (bytevector-length ba)))
    (and (= len (bytevector-length bb))
         (let loop ((i 0) (diff 0))
           (if (= i len)
               (zero? diff)
               (loop (+ i 1)
                     (logior diff (logxor (bytevector-u8-ref ba i)
                                          (bytevector-u8-ref bb i)))))))))

(define (uuid-v4)
  (let ((bv (gen-random-bv 16 %gcry-strong-random)))
    (bytevector-u8-set! bv 6 (logior #x40 (logand (bytevector-u8-ref bv 6) #x0f)))
    (bytevector-u8-set! bv 8 (logior #x80 (logand (bytevector-u8-ref bv 8) #x3f)))
    (define (hex-range start end)
      (call-with-output-string
        (lambda (out)
          (let loop ((i start))
            (when (< i end)
              (format out "~2,'0x" (bytevector-u8-ref bv i))
              (loop (+ i 1)))))))
    (string-append (hex-range 0 4) "-"
                   (hex-range 4 6) "-"
                   (hex-range 6 8) "-"
                   (hex-range 8 10) "-"
                   (hex-range 10 16))))

(define (monotonic-seconds)
  (/ (get-internal-real-time) internal-time-units-per-second))

(define (with-db database proc)
  (let ((db (sqlite-open database)))
    (dynamic-wind
      (lambda () (sqlite-busy-timeout db 10000))
      (lambda () (proc db))
      (lambda () (sqlite-close db)))))

(define (with-stmt db sql proc)
  (let ((stmt (sqlite-prepare db sql)))
    (dynamic-wind
      (lambda () #f)
      (lambda () (proc stmt))
      (lambda () (sqlite-finalize stmt)))))

(define (with-transaction db proc)
  (sqlite-exec db "BEGIN IMMEDIATE")
  (catch #t
    (lambda ()
      (let ((result (proc)))
        (sqlite-exec db "COMMIT")
        result))
    (lambda args
      (catch 'sqlite-error
        (lambda () (sqlite-exec db "ROLLBACK"))
        (lambda _ #f))
      (apply throw args))))

(define* (wait-for-users-table database #:key (timeout-s 60))
  (let ((deadline (+ (monotonic-seconds) timeout-s)))
    (let loop ()
      (let ((found?
             (and (file-exists? database)
                  (catch 'sqlite-error
                    (lambda ()
                      (with-db database
                        (lambda (db)
                          (with-stmt db
                            "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'Users'"
                            (lambda (stmt)
                              (and (sqlite-step stmt) #t))))))
                    (lambda _
                      ;; Fresh databases may still be locked or migrating while Servarr starts.
                      #f)))))
        (unless found?
          (when (>= (monotonic-seconds) deadline)
            (error (string-append "Users table was not created in " database)))
          (sleep 1)
          (loop))))))

(define (rstrip-crlf bv)
  (let loop ((end (bytevector-length bv)))
    (if (and (> end 0)
             (let ((b (bytevector-u8-ref bv (- end 1))))
               (or (= b 10) (= b 13))))
        (loop (- end 1))
        (let ((out (make-bytevector end)))
          (bytevector-copy! bv 0 out 0 end)
          out))))

(define (read-password password-file)
  (let* ((raw (call-with-input-file password-file get-bytevector-all #:binary #t))
         (bytes (if (eof-object? raw) (make-bytevector 0) (rstrip-crlf raw))))
    (when (zero? (bytevector-length bytes))
      (error "admin password must not be empty"))
    bytes))

(define (password-matches? password username current-username current-hash current-salt iterations)
  (and (string? current-username)
       (string=? current-username username)
       (string? current-hash)
       (not (string-null? current-hash))
       (string? current-salt)
       (not (string-null? current-salt))
       (integer? iterations)
       (> iterations 0)
       (let ((salt-bytes
              (catch #t
                (lambda ()
                  (base64-decode current-salt base64-alphabet #f #t #t))
                (lambda _ #f))))
         (and salt-bytes
              (constant-time=?
               current-hash
               (base64-encode (pbkdf2-hmac-sha512 password salt-bytes iterations 32)))))))

(define* (provision! database password-file username #:key (timeout-s 60))
  (let ((password (read-password password-file)))
    (wait-for-users-table database #:timeout-s timeout-s)
    (let ((deadline (+ (monotonic-seconds) (min timeout-s 30))))
      (let loop ()
        (let ((attempt
               (catch 'sqlite-error
                 (lambda ()
                   (cons 'ok
                         (with-db database
                           (lambda (db)
                             (with-transaction db
                               (lambda ()
                                 (let ((user
                                        (with-stmt db
                                          "SELECT \"Id\", \"Username\", \"Password\", \"Salt\", \"Iterations\" FROM \"Users\" ORDER BY \"Id\" LIMIT 1"
                                          sqlite-step)))
                                   (if (and user
                                            (password-matches?
                                             password
                                             username
                                             (vector-ref user 1)
                                             (vector-ref user 2)
                                             (vector-ref user 3)
                                             (vector-ref user 4)))
                                       #f
                                       (let* ((iterations 10000)
                                              (salt (gen-random-bv 16 %gcry-strong-random))
                                              (password-hash
                                               (base64-encode
                                                (pbkdf2-hmac-sha512 password salt iterations 32)))
                                              (salt-b64 (base64-encode salt)))
                                         (if (not user)
                                             (with-stmt db
                                               "INSERT INTO \"Users\" (\"Identifier\", \"Username\", \"Password\", \"Salt\", \"Iterations\") VALUES (?, ?, ?, ?, ?)"
                                               (lambda (stmt)
                                                 (sqlite-bind-arguments stmt
                                                                        (uuid-v4)
                                                                        username
                                                                        password-hash
                                                                        salt-b64
                                                                        iterations)
                                                 (sqlite-step stmt)))
                                             (with-stmt db
                                               "UPDATE \"Users\" SET \"Username\" = ?, \"Password\" = ?, \"Salt\" = ?, \"Iterations\" = ? WHERE \"Id\" = ?"
                                               (lambda (stmt)
                                                 (sqlite-bind-arguments stmt
                                                                        username
                                                                        password-hash
                                                                        salt-b64
                                                                        iterations
                                                                        (vector-ref user 0))
                                                 (sqlite-step stmt))))
                                         #t)))))))))
                 (lambda args
                   (cons 'err args)))))
          (if (eq? (car attempt) 'ok)
              (cdr attempt)
              (if (>= (monotonic-seconds) deadline)
                  (apply throw (cdr attempt))
                  (begin
                    (usleep 500000)
                    (loop)))))))))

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
    (unless (= (length args) 3)
      (display "usage: servarr-provision-admin-auth DB PASSWORD_FILE USERNAME\n"
               (current-error-port))
      (exit 2))
    (catch #t
      (lambda ()
        (provision! (car args) (cadr args) (caddr args)))
      (lambda (key . err-args)
        (format (current-error-port)
                "servarr-provision-admin-auth: ~a~%"
                (format-error key err-args))
        (exit 1)))))
