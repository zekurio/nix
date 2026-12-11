(define-module (aurral_provision)
  #:use-module (ice-9 format)
  #:use-module (json)
  #:use-module (rnrs bytevectors)
  #:use-module (rnrs io ports)
  #:use-module (web client)
  #:use-module (web response)
  #:export (read-cred
            wait-until-live!
            provision!
            main))

(define (read-cred creds-dir name)
  (let* ((path (string-append creds-dir "/" name))
         (val (string-trim-both (call-with-input-file path get-string-all))))
    (when (string-null? val)
      (error (string-append "Credential is empty: " name)))
    val))

(define (body->string body)
  (cond
   ((string? body) body)
   ((bytevector? body) (utf8->string body))
   (else "")))

(define* (do-http-request method uri #:key (headers '()) (body #f) (timeout-ms 15000))
  (let ((port (open-socket-for-uri uri)))
    (catch #t
      (lambda ()
        (let ((tv (cons (quotient timeout-ms 1000)
                        (* (remainder timeout-ms 1000) 1000))))
          (setsockopt port SOL_SOCKET SO_RCVTIMEO tv)
          (setsockopt port SOL_SOCKET SO_SNDTIMEO tv))
        (call-with-values
            (lambda ()
              (http-request uri
                            #:method method
                            #:port port
                            #:headers headers
                            #:body (and body (string->utf8 body))))
          (lambda (response resp-body)
            (list (cons 'status (response-code response))
                  (cons 'body (body->string resp-body))))))
      (lambda args
        (unless (port-closed? port)
          (close-port port))
        (apply throw args)))))

(define* (default-http-get uri #:key (headers '()) (timeout-ms 15000))
  (do-http-request 'GET uri #:headers headers #:timeout-ms timeout-ms))

(define* (default-http-post uri #:key (headers '()) (body "") (timeout-ms 15000))
  (do-http-request 'POST uri #:headers headers #:body body #:timeout-ms timeout-ms))

(define (ok-status? status)
  (and (integer? status) (<= 200 status 299)))

(define (check-ok! res label)
  (let ((status (assq-ref res 'status))
        (body (assq-ref res 'body)))
    (unless (ok-status? status)
      (error (format #f "~a failed with HTTP ~a: ~a" label status body)))
    res))

(define* (wait-until-live! #:key
                           api
                           (max-attempts 150)
                           (delay-ms 2000)
                           (timeout-ms 5000)
                           (get-fn default-http-get))
  (let loop ((attempt 1))
    (let ((ok?
           (catch #t
             (lambda ()
               (let ((res (get-fn (string-append api "/health/live")
                                  #:timeout-ms timeout-ms)))
                 (ok-status? (assq-ref res 'status))))
             (lambda _ #f))))
      (cond
       (ok? #t)
       ((< attempt max-attempts)
        (usleep (* delay-ms 1000))
        (loop (+ attempt 1)))
       (else
        (error (string-append "Aurral did not become healthy at " api "/health/live")))))))

(define* (provision! #:key
                     api
                     creds-dir
                     admin-user
                     music-dir
                     slskd-url
                     prowlarr-url
                     sabnzbd-url
                     sabnzbd-category
                     (get-fn default-http-get)
                     (post-fn default-http-post)
                     (timeout-ms 15000))
  (wait-until-live! #:api api #:get-fn get-fn)

  ;; Never swallow errors on the bootstrap probe: until onboarding completes,
  ;; Aurral serves its API without authentication.
  (let* ((bootstrap-res
          (check-ok!
           (get-fn (string-append api "/health/bootstrap") #:timeout-ms timeout-ms)
           "GET /health/bootstrap"))
         (bootstrap (json-string->scm (assq-ref bootstrap-res 'body))))
    (when (eq? #t (assoc-ref bootstrap "onboardingRequired"))
      (check-ok!
       (post-fn (string-append api "/onboarding/complete")
                #:timeout-ms timeout-ms
                #:headers '((content-type . (application/json)))
                #:body (scm->json-string
                        `(("authUser" . ,admin-user)
                          ("authPassword" . ,(read-cred creds-dir "admin_password"))
                          ("downloadFolderPath" . ,music-dir)
                          ("security" . (("localNetworkBypass" . (("enabled" . #f))))))))
       "POST /onboarding/complete")))

  ;; Each integration merges into stored state so UI priorities/indexers survive.
  (check-ok!
   (post-fn (string-append api "/settings")
            #:timeout-ms timeout-ms
            #:headers `((content-type . (application/json))
                        (x-api-key . ,(read-cred creds-dir "aurral_api_key")))
            #:body (scm->json-string
                    `(("integrations" .
                       (("slskd" .
                         (("enabled" . #t)
                          ("url" . ,slskd-url)
                          ("apiKey" . ,(read-cred creds-dir "slskd_api_key"))))
                        ("prowlarr" .
                         (("enabled" . #t)
                          ("url" . ,prowlarr-url)
                          ("apiKey" . ,(read-cred creds-dir "prowlarr_api_key"))))
                        ("sabnzbd" .
                         (("enabled" . #t)
                          ("url" . ,sabnzbd-url)
                          ("apiKey" . ,(read-cred creds-dir "sabnzbd_api_key"))
                          ("category" . ,sabnzbd-category))))))))
   "POST /settings"))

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
  (let ((args (cdr argv))
        (creds-dir (getenv "CREDENTIALS_DIRECTORY")))
    (when (or (not (= (length args) 1))
              (string-null? (string-trim-both (car args)))
              (not creds-dir)
              (string-null? (string-trim-both creds-dir)))
      (display "usage: CREDENTIALS_DIRECTORY=DIR aurral-provision CONFIG_JSON\n"
               (current-error-port))
      (exit 2))
    (catch #t
      (lambda ()
        (let ((cfg (json-string->scm (call-with-input-file (car args) get-string-all))))
          (provision! #:api (assoc-ref cfg "api")
                      #:creds-dir creds-dir
                      #:admin-user (assoc-ref cfg "admin-user")
                      #:music-dir (assoc-ref cfg "music-dir")
                      #:slskd-url (assoc-ref cfg "slskd-url")
                      #:prowlarr-url (assoc-ref cfg "prowlarr-url")
                      #:sabnzbd-url (assoc-ref cfg "sabnzbd-url")
                      #:sabnzbd-category (assoc-ref cfg "sabnzbd-category"))))
      (lambda (key . err-args)
        (format (current-error-port)
                "aurral-provision: ~a~%"
                (format-error key err-args))
        (exit 1)))))
