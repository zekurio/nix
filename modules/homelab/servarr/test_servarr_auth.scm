(use-modules (gcrypt base64)
             (ice-9 ftw)
             (rnrs bytevectors)
             (rnrs io ports)
             (servarr_auth)
             (sqlite3)
             (srfi srfi-64))

(define %schema
  "CREATE TABLE \"Users\" (
     \"Id\" INTEGER PRIMARY KEY AUTOINCREMENT,
     \"Identifier\" TEXT NOT NULL,
     \"Username\" TEXT NOT NULL,
     \"Password\" TEXT NOT NULL,
     \"Salt\" TEXT,
     \"Iterations\" INTEGER
   );")

(define (delete-tree path)
  (when (file-exists? path)
    (nftw path
          (lambda (filename _statinfo flag _base _level)
            (if (eq? flag 'directory-processed)
                (rmdir filename)
                (delete-file filename))
            #t)
          'depth)))

(define (write-bytes path bv)
  (call-with-output-file path
    (lambda (port) (put-bytevector port bv))
    #:binary #t))

(define (with-fixture proc)
  (let* ((dir (mkdtemp (string-append (or (getenv "TMPDIR") "/tmp") "/servarr-auth-test-XXXXXX")))
         (db-path (string-append dir "/servarr.db"))
         (pw-path (string-append dir "/password")))
    (dynamic-wind
      (lambda ()
        (write-bytes pw-path (string->utf8 "hunter2\r\n"))
        (let ((db (sqlite-open db-path)))
          (sqlite-exec db %schema)
          (sqlite-close db)))
      (lambda () (proc db-path pw-path))
      (lambda () (delete-tree dir)))))

(test-begin "servarr-auth")

(test-equal "pbkdf2-hmac-sha512 matches Servarr / Python hashlib vector"
  "9etIsDZHr4PY796bHSONEsgsJWsjrYITbgYwiVM19ng="
  (base64-encode (pbkdf2-hmac-sha512 (string->utf8 "hunter2")
                                     (string->utf8 "saltsaltsaltsalt")
                                     10000
                                     32)))

(test-assert "inserts then skips when unchanged"
  (with-fixture
    (lambda (db pw)
      (and (eq? #t (provision! db pw "zekurio" #:timeout-s 5))
           (eq? #f (provision! db pw "zekurio" #:timeout-s 5))))))

(test-assert "updates changed password and recovers corrupt salt"
  (with-fixture
    (lambda (db pw)
      (provision! db pw "zekurio" #:timeout-s 5)
      (write-bytes pw (string->utf8 "new-secret\n"))
      (let ((updated? (provision! db pw "zekurio" #:timeout-s 5))
            (skipped? (provision! db pw "zekurio" #:timeout-s 5)))
        (let ((conn (sqlite-open db)))
          (sqlite-exec conn "UPDATE \"Users\" SET \"Salt\" = '!!!not-base64!!!'")
          (sqlite-close conn))
        (and (eq? #t updated?)
             (eq? #f skipped?)
             (eq? #t (provision! db pw "zekurio" #:timeout-s 5)))))))

(test-error "rejects empty password"
  #t
  (with-fixture
    (lambda (db pw)
      (write-bytes pw (string->utf8 "\r\n"))
      (provision! db pw "zekurio" #:timeout-s 5))))

(let ((failures (test-runner-fail-count (test-runner-current))))
  (test-end "servarr-auth")
  (when (> failures 0)
    (exit 1)))
