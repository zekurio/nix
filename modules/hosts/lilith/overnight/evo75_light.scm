(define-module (evo75_light)
  #:use-module (ice-9 binary-ports)
  #:use-module (ice-9 ftw)
  #:use-module (ice-9 textual-ports)
  #:use-module (rnrs bytevectors)
  #:use-module (srfi srfi-1)
  #:export (via-device?
            lights-off!
            lights-restore!
            main))

;; The EVO75 runs QMK with VIA's raw HID protocol, version 12. A message is
;; 32 bytes, and the reply repeats its command, channel and value id.
(define report-size 32)
(define set-value #x07)
(define get-value #x08)
(define brightness 1)

;; VIA's channels for the board's two zones, rgblight and rgb_matrix.
(define channels '(2 3))

(define (via-device? uevent descriptor)
  ;; The keyboard has three HID interfaces. VIA's has usage page 0xFF60 and
  ;; usage 0x61, which open its report descriptor.
  (and (string-contains uevent "HID_ID=0003:000036B0:0000311E")
       (>= (bytevector-length descriptor) 5)
       (equal? '(#x06 #x60 #xff #x09 #x61)
               (take (bytevector->u8-list descriptor) 5))))

(define (find-device)
  (define root "/sys/class/hidraw")
  (define (matches? name)
    (let ((dir (string-append root "/" name "/device/")))
      (via-device?
       (call-with-input-file (string-append dir "uevent") get-string-all)
       (call-with-input-file (string-append dir "report_descriptor")
         (lambda (port)
           (let ((data (get-bytevector-all port)))
             (if (eof-object? data) (make-bytevector 0) data)))
         #:binary #t))))
  (let ((name (find matches?
                    (or (scandir root (lambda (name)
                                        (string-prefix? "hidraw" name)))
                        '()))))
    (unless name
      (error "EVO75 not found"))
    (string-append "/dev/" name)))

(define (pad message size)
  (append message (make-list (- size (length message)) 0)))

(define (exchange-on port)
  (lambda (message)
    ;; hidraw expects a report number first, 0 for a device without them.
    (put-bytevector port (u8-list->bytevector
                          (cons 0 (pad message report-size))))
    (force-output port)
    ;; Skip replies to another program, such as the web configurator.
    (let loop ((attempts 10))
      (when (or (zero? attempts)
                (null? (car (select (list port) '() '() 1))))
        (error "EVO75 did not answer" message))
      (let ((reply (bytevector->u8-list (get-bytevector-n port report-size))))
        (if (equal? (take reply 3) (take message 3))
            reply
            (loop (- attempts 1)))))))

(define (lights-off! exchange! state-file)
  (let ((levels (map (lambda (channel)
                       (cons channel
                             (fourth (exchange!
                                      (list get-value channel brightness)))))
                     channels)))
    (call-with-output-file state-file
      (lambda (port) (write levels port)))
    ;; Without VIA's save command the change stays out of the EEPROM, so
    ;; replugging the keyboard also brings its lights back.
    (for-each (lambda (channel)
                (exchange! (list set-value channel brightness 0)))
              channels)))

(define (lights-restore! exchange! state-file)
  (for-each (lambda (entry)
              (exchange! (list set-value (car entry) brightness (cdr entry))))
            (call-with-input-file state-file read)))

(define (main argv)
  (define (run action state-file)
    (let ((port (open-file (find-device) "r+0b")))
      (action (exchange-on port) state-file)
      (close-port port)))
  (let* ((args (cdr argv))
         (action (and (= (length args) 2)
                      (assoc-ref `(("off" . ,lights-off!)
                                   ("restore" . ,lights-restore!))
                                 (car args)))))
    (unless action
      (display "usage: evo75-light off|restore STATE-FILE\n"
               (current-error-port))
      (exit 2))
    (run action (cadr args))))
