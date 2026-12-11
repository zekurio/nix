(use-modules (feishin_shade)
             (srfi srfi-64))

(test-begin "feishin-shade")

(test-equal "lightness 97 maps to index 0" 0 (nearest-shade "97"))
(test-equal "lightness 60 maps to index 4" 4 (nearest-shade "60"))
(test-equal "numeric lightness 52 maps to index 6" 6 (nearest-shade 52))
(test-equal "lightness 20 maps to index 9" 9 (nearest-shade "20"))

(test-equal "transforms primaryShade map in theme JSON"
  '(("mantineOverride" . (("primaryShade" . (("dark" . 4) ("light" . 8))))))
  (transform-theme
   '(("mantineOverride" . (("primaryShade" . (("dark" . "61") ("light" . "39"))))))))

(let ((failures (test-runner-fail-count (test-runner-current))))
  (test-end "feishin-shade")
  (when (> failures 0)
    (exit 1)))
