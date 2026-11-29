(ns test-greeter-cache
  (:require [babashka.fs :as fs]
            [cheshire.core :as json]
            [clojure.test :refer [deftest is run-tests]]
            [greeter-cache :as gc]))

(deftest filters-uncached-and-traversal-paths
  (let [cache "/var/lib/dms-greeter"
        input {"wallpaperPath" "/var/lib/dms-greeter/bg.png"
               "wallpaperPathDark" "/home/zekurio/Meine Dateien/bg.png"
               "wallpaperPathLight" "/var/lib/dms-greeter/.."
               "customThemeFile" ""
               "monitorWallpapers" {"DP-1" "/var/lib/dms-greeter/m1.png"
                                    "DP-2" "/mnt/nfs/m2.png"}
               "other" 123}]
    (is (= {"wallpaperPath" "/var/lib/dms-greeter/bg.png"
            "customThemeFile" ""
            "monitorWallpapers" {"DP-1" "/var/lib/dms-greeter/m1.png"}
            "other" 123}
           (gc/filter-local-assets cache input)))))

(deftest promote-skips-when-uncached-and-moves-when-clean
  (let [root (fs/create-temp-dir {:prefix "greeter-test-"})
        stage (str (fs/path root "stage"))
        cache (str (fs/path root "cache"))]
    (try
      (fs/create-dirs stage)
      (fs/create-dirs cache)
      (spit (str (fs/path stage "bg.png")) "img")
      (spit (str (fs/path stage "session.json"))
            (json/generate-string {"wallpaperPath" "/nfs/missing.png"}))
      (is (false? (gc/promote! {:stage-dir stage :cache-dir cache})))
      (is (not (fs/exists? (fs/path cache "bg.png"))))

      (spit (str (fs/path stage "session.json"))
            (json/generate-string {"wallpaperPath" (str cache "/bg.png")}))
      (is (true? (gc/promote! {:stage-dir stage :cache-dir cache})))
      (is (= "img" (slurp (str (fs/path cache "bg.png")))))
      (is (= {"wallpaperPath" (str cache "/bg.png")}
             (json/parse-string (slurp (str (fs/path cache "session.json"))) false)))
      (finally
        (fs/delete-tree root)))))

(let [{:keys [fail error]} (run-tests 'test-greeter-cache)]
  (when (pos? (+ fail error))
    (System/exit 1)))
