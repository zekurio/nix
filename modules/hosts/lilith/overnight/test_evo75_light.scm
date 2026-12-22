(use-modules (evo75_light)
             (rnrs bytevectors)
             (srfi srfi-1)
             (srfi srfi-64))

(define uevent "DRIVER=hid-generic\nHID_ID=0003:000036B0:0000311E\n")

(test-begin "evo75-light")

(test-assert "matches only VIA's interface of the EVO75"
  (let ((via (u8-list->bytevector '(#x06 #x60 #xff #x09 #x61 #xa1)))
        (keys (u8-list->bytevector '(#x05 #x01 #x09 #x06 #xa1 #x01))))
    (and (via-device? uevent via)
         (not (via-device? uevent keys))
         (not (via-device? uevent (make-bytevector 0)))
         (not (via-device? "HID_ID=0003:00003554:0000F509\n" via)))))

(test-equal "darkens both zones and restores their brightness"
  '(((2 . 0) (3 . 0)) ((2 . 60) (3 . 255)))
  (let* ((levels (list (cons 2 60) (cons 3 255)))
         (state-file (string-append (or (getenv "TMPDIR") "/tmp")
                                    "/evo75-test-" (number->string (getpid))))
         (exchange! (lambda (message)
                      (let ((channel (second message)))
                        (when (= #x07 (first message))
                          (set! levels
                                (map (lambda (entry)
                                       (if (= channel (car entry))
                                           (cons channel (fourth message))
                                           entry))
                                     levels)))
                        (list (first message) channel (third message)
                              (assv-ref levels channel))))))
    (lights-off! exchange! state-file)
    (let ((dark levels))
      (lights-restore! exchange! state-file)
      (delete-file state-file)
      (list dark levels))))

(let ((failures (test-runner-fail-count (test-runner-current))))
  (test-end "evo75-light")
  (when (> failures 0)
    (exit 1)))
