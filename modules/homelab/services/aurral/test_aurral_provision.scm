(use-modules (aurral_provision)
             (ice-9 ftw)
             (json)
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

(define (with-creds proc)
  (let ((dir (mkdtemp (string-append (or (getenv "TMPDIR") "/tmp") "/aurral-test-XXXXXX"))))
    (dynamic-wind
      (lambda ()
        (for-each
         (lambda (entry)
           (call-with-output-file (string-append dir "/" (car entry))
             (lambda (port) (display (cdr entry) port))))
         '(("admin_password" . "pw\r\n")
           ("aurral_api_key" . "ak\n")
           ("slskd_api_key" . "sk\n")
           ("prowlarr_api_key" . "pk\n")
           ("sabnzbd_api_key" . "sbk\n"))))
      (lambda () (proc dir))
      (lambda () (delete-tree dir)))))

(test-begin "aurral-provision")

(test-assert "runs onboarding and settings when required"
  (with-creds
    (lambda (creds)
      (let ((posts '()))
        (provision!
         #:api "http://127.0.0.1:3001/api"
         #:creds-dir creds
         #:admin-user "zekurio"
         #:music-dir "/tank/media/music"
         #:slskd-url "http://127.0.0.1:5030/slskd"
         #:prowlarr-url "http://127.0.0.1:9696/prowlarr"
         #:sabnzbd-url "http://127.0.0.1:6789/sabnzbd"
         #:sabnzbd-category "aurral"
         #:get-fn (lambda* (url #:key timeout-ms)
                    (cond
                     ((string-suffix? "/health/live" url)
                      '((status . 200) (body . "ok")))
                     ((string-suffix? "/health/bootstrap" url)
                      '((status . 200) (body . "{\"onboardingRequired\":true}")))))
         #:post-fn (lambda* (url #:key headers body timeout-ms)
                     (set! posts (append posts (list (list url headers body))))
                     '((status . 200) (body . "{}"))))
        (and (= 2 (length posts))
             (let* ((first-post (car posts))
                    (first-url (car first-post))
                    (first-body (json-string->scm (caddr first-post)))
                    (second-post (cadr posts))
                    (second-url (car second-post))
                    (second-headers (cadr second-post))
                    (second-body (json-string->scm (caddr second-post)))
                    (sabnzbd (assoc-ref (assoc-ref second-body "integrations") "sabnzbd")))
               (and (string-suffix? "/onboarding/complete" first-url)
                    (equal? "pw" (assoc-ref first-body "authPassword"))
                    (string-suffix? "/settings" second-url)
                    (equal? "ak" (assq-ref second-headers 'x-api-key))
                    (equal? "sbk" (assoc-ref sabnzbd "apiKey")))))))))

(test-assert "fails hard if bootstrap endpoint errors"
  (with-creds
    (lambda (creds)
      (let ((posts '())
            (failed? #f))
        (catch #t
          (lambda ()
            (provision!
             #:api "http://127.0.0.1:3001/api"
             #:creds-dir creds
             #:admin-user "zekurio"
             #:music-dir "/tank/media/music"
             #:slskd-url "http://127.0.0.1:5030/slskd"
             #:prowlarr-url "http://127.0.0.1:9696/prowlarr"
             #:sabnzbd-url "http://127.0.0.1:6789/sabnzbd"
             #:sabnzbd-category "aurral"
             #:get-fn (lambda* (url #:key timeout-ms)
                        (if (string-suffix? "/health/live" url)
                            '((status . 200) (body . "ok"))
                            '((status . 503) (body . "down"))))
             #:post-fn (lambda* (url #:key headers body timeout-ms)
                         (set! posts (append posts (list (list url headers body))))
                         '((status . 200) (body . "{}")))))
          (lambda _
            (set! failed? #t)))
        (and failed? (null? posts))))))

(let ((failures (test-runner-fail-count (test-runner-current))))
  (test-end "aurral-provision")
  (when (> failures 0)
    (exit 1)))
