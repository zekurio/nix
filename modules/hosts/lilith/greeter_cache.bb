(ns greeter-cache
  (:require [babashka.fs :as fs]
            [babashka.process :as p]
            [cheshire.core :as json]
            [clojure.string :as str])
  (:import [java.nio.file Files StandardCopyOption]
           [java.nio.file.attribute PosixFilePermissions]))

(def ^:private json-files ["session.json" "settings.json"])

(defn cached-path?
  "True if v is empty or a single filename directly inside cache-dir (no .. or subdirs)."
  [cache-dir v]
  (and (string? v)
       (or (empty? v)
           (let [prefix (str (str/replace cache-dir #"/+$" "") "/")]
             (and (str/starts-with? v prefix)
                  (let [leaf (subs v (count prefix))]
                    (and (not (str/blank? leaf))
                         (not (str/includes? leaf "/"))
                         (not= leaf ".")
                         (not= leaf ".."))))))))

(defn filter-local-assets [cache-dir data]
  (if-not (map? data)
    data
    (reduce-kv
     (fn [acc k v]
       (cond
         (re-matches #"^(wallpaperPath(Light|Dark)?|customThemeFile)$" k)
         (if (or (nil? v) (cached-path? cache-dir v))
           (assoc acc k v)
           acc)

         (and (re-matches #"^monitorWallpapers(Light|Dark)?$" k) (map? v))
         (assoc acc k (into {} (filter (fn [[_ mv]] (cached-path? cache-dir mv)) v)))

         :else
         (assoc acc k v)))
     {}
     data)))

(defn- write-atomic-owned! [target-path content owner]
  (let [target (fs/path target-path)
        parent (fs/parent target)
        tmp (fs/create-temp-file {:dir parent :prefix (str "." (fs/file-name target) ".") :suffix ".tmp"})]
    (try
      (spit (str tmp) content)
      (Files/setPosixFilePermissions tmp (PosixFilePermissions/fromString "rw-r--r--"))
      (when owner
        (let [{:keys [exit err]} (p/sh {:out :string :err :string} "chown" owner (str tmp))]
          (when-not (zero? exit)
            (throw (ex-info (str "chown " owner " failed: " (str/trim err)) {})))))
      (Files/move tmp target (into-array java.nio.file.CopyOption
                                         [StandardCopyOption/REPLACE_EXISTING
                                          StandardCopyOption/ATOMIC_MOVE]))
      (finally
        (fs/delete-if-exists tmp)))))

(defn sanitize!
  [{:keys [cache-dir owner]}]
  (when (fs/directory? cache-dir)
    (doseq [name json-files
            :let [path (str (fs/path cache-dir name))]
            :when (fs/regular-file? path)]
      (try
        (let [orig (json/parse-string (slurp path) false)
              filtered (filter-local-assets cache-dir orig)]
          (when (not= orig filtered)
            (write-atomic-owned! path (str (json/generate-string filtered {:pretty true}) "\n") owner)))
        (catch Exception e
          (binding [*out* *err*]
            (println (str "greeter-cache: removing unreadable " path ": " (ex-message e))))
          (fs/delete-if-exists path))))))

(defn promote!
  "Move staged files into cache-dir only if every staged JSON asset path is local."
  [{:keys [stage-dir cache-dir]}]
  (let [all-local?
        (every?
         (fn [name]
           (let [path (str (fs/path stage-dir name))]
             (if-not (fs/regular-file? path)
               true
               (let [orig (json/parse-string (slurp path) false)
                     filtered (filter-local-assets cache-dir orig)]
                 (if (= orig filtered)
                   true
                   (do
                     (binding [*out* *err*]
                       (println (str "greeter-cache: skipping sync, " name " still references uncached assets")))
                     false))))))
         json-files)]
    (when all-local?
      (let [json-set (set json-files)
            entries (fs/list-dir stage-dir)]
        ;; Move assets first, then metadata JSON files so readers never see
        ;; references to assets that have not landed yet.
        (doseq [entry entries
                :let [fname (fs/file-name entry)]
                :when (and (fs/regular-file? entry) (not (contains? json-set fname)))]
          (Files/move entry (fs/path cache-dir fname)
                      (into-array java.nio.file.CopyOption
                                  [StandardCopyOption/REPLACE_EXISTING
                                   StandardCopyOption/ATOMIC_MOVE])))
        (doseq [fname json-files
                :let [src (fs/path stage-dir fname)]
                :when (fs/regular-file? src)]
          (Files/move src (fs/path cache-dir fname)
                      (into-array java.nio.file.CopyOption
                                  [StandardCopyOption/REPLACE_EXISTING
                                   StandardCopyOption/ATOMIC_MOVE])))))
    all-local?))

(defn -main [& args]
  (let [[cmd & more] args]
    (try
      (case cmd
        "sanitize"
        (let [[cache-dir owner] more]
          (when (str/blank? cache-dir)
            (throw (ex-info "usage: greeter-cache sanitize CACHE_DIR [USER:GROUP]" {})))
          (sanitize! {:cache-dir cache-dir :owner owner}))

        "promote"
        (let [[stage-dir cache-dir] more]
          (when (or (str/blank? stage-dir) (str/blank? cache-dir))
            (throw (ex-info "usage: greeter-cache promote STAGE_DIR CACHE_DIR" {})))
          (promote! {:stage-dir stage-dir :cache-dir cache-dir}))

        (do
          (binding [*out* *err*]
            (println "usage: greeter-cache sanitize|promote ..."))
          (System/exit 2)))
      (catch Exception e
        (binding [*out* *err*]
          (println (str "greeter-cache: " (ex-message e))))
        (System/exit 1)))))

(when (= *file* (System/getProperty "babashka.file"))
  (apply -main *command-line-args*))
