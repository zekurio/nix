(ns test-feishin-shade
  (:require [clojure.test :refer [deftest is run-tests]]
            [feishin-shade :as fs-shade]))

(deftest maps-lightness-percent-to-nearest-ramp-index
  (is (= 0 (fs-shade/nearest-shade "97")))
  (is (= 4 (fs-shade/nearest-shade "60")))
  (is (= 6 (fs-shade/nearest-shade 52)))
  (is (= 9 (fs-shade/nearest-shade "20")))
  (is (= {"mantineOverride" {"primaryShade" {"dark" 4 "light" 8}}}
         (fs-shade/transform-theme
          {"mantineOverride" {"primaryShade" {"dark" "61" "light" "39"}}}))))

(let [{:keys [fail error]} (run-tests 'test-feishin-shade)]
  (when (pos? (+ fail error))
    (System/exit 1)))
