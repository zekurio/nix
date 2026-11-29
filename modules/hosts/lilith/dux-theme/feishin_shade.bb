(ns feishin-shade
  (:require [babashka.fs :as fs]
            [cheshire.core :as json]
            [clojure.string :as str])
  (:import [java.nio.file Files StandardCopyOption]
           [java.nio.file.attribute PosixFilePermissions]))

;; Feishin 1.17's ten-step Mantine primary palette lightness ramp.
(def ^:private ramp [0.96 0.907 0.805 0.697 0.605 0.547 0.518 0.445 0.395 0.34])

(defn nearest-shade [lightness-pct]
  (let [l (/ (Double/parseDouble (str lightness-pct)) 100.0)]
    (first
     (apply min-key
            (fn [[_ v]] (Math/abs (- v l)))
            (map-indexed vector ramp)))))

(defn transform-theme [data]
  (update-in data ["mantineOverride" "primaryShade"]
             (fn [shades]
               (when (map? shades)
                 (into {} (map (fn [[k v]] [k (nearest-shade v)]) shades))))))

(defn -main [& args]
  (let [[theme-file] args]
    (when (str/blank? theme-file)
      (binding [*out* *err*]
        (println "usage: feishin-primary-shade THEME_JSON"))
      (System/exit 2))
    (try
      (let [data (json/parse-string (slurp theme-file) false)
            updated (transform-theme data)
            target (fs/path theme-file)
            parent (or (fs/parent target) (fs/path "."))
            tmp (fs/create-temp-file {:dir parent :prefix ".dux-" :suffix ".json"})]
        (try
          (spit (str tmp) (str (json/generate-string updated {:pretty true}) "\n"))
          (Files/setPosixFilePermissions tmp (PosixFilePermissions/fromString "rw-r--r--"))
          (Files/move tmp target (into-array java.nio.file.CopyOption
                                             [StandardCopyOption/REPLACE_EXISTING
                                              StandardCopyOption/ATOMIC_MOVE]))
          (finally
            (fs/delete-if-exists tmp))))
      (catch Exception e
        (binding [*out* *err*]
          (println (str "feishin-primary-shade: " (ex-message e))))
        (System/exit 1)))))

(when (= *file* (System/getProperty "babashka.file"))
  (apply -main *command-line-args*))
