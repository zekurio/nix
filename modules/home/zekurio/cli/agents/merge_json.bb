(ns merge-json
  (:require [babashka.fs :as fs]
            [cheshire.core :as json]
            [clojure.string :as str])
  (:import [java.nio ByteBuffer]
           [java.nio.channels FileChannel]
           [java.nio.charset StandardCharsets]
           [java.nio.file Files OpenOption StandardCopyOption StandardOpenOption]
           [java.nio.file.attribute PosixFilePermissions]))

(defn strip-jsonc-comments
  "Strip // and /* */ comments outside string literals so JSONC configs parse."
  [^String s]
  (let [n (.length s)
        sb (StringBuilder. n)]
    (loop [i 0
           in-str false
           esc false]
      (if (>= i n)
        (.toString sb)
        (let [c (.charAt s i)
              nxt (when (< (inc i) n) (.charAt s (inc i)))]
          (cond
            in-str
            (do
              (.append sb c)
              (recur (inc i) (if esc true (not= c \")) (and (not esc) (= c \\))))

            (= c \")
            (do
              (.append sb c)
              (recur (inc i) true false))

            (and (= c \/) (= nxt \/))
            (let [nl (.indexOf s (int \newline) (+ i 2))]
              (if (neg? nl)
                (.toString sb)
                (recur nl false false)))

            (and (= c \/) (= nxt \*))
            (let [end (.indexOf s "*/" (+ i 2))]
              (if (neg? end)
                (throw (ex-info "Unterminated block comment in JSONC" {}))
                (recur (+ end 2) false false)))

            :else
            (do
              (.append sb c)
              (recur (inc i) false false))))))))

(defn deep-merge
  "Recursively merge maps; non-map values in extra replace base."
  [base extra]
  (if (and (map? base) (map? extra))
    (reduce-kv (fn [acc k v]
                 (assoc acc k (if (contains? acc k)
                                (deep-merge (get acc k) v)
                                v)))
               base
               extra)
    extra))

(defn dissoc-path
  "Remove a nested key path (vector of string keys) from map m if present."
  [m ks]
  (cond
    (or (not (map? m)) (empty? ks)) m
    (= 1 (count ks)) (dissoc m (first ks))
    :else
    (let [[k & more] ks
          sub (get m k)]
      (if (map? sub)
        (assoc m k (dissoc-path sub more))
        m))))

(defn apply-changes [original settings delete-paths]
  (let [cleaned (reduce dissoc-path original delete-paths)]
    (deep-merge cleaned settings)))

(defn write-atomic! [target-path ^String content]
  (let [path (fs/path target-path)
        parent (or (fs/parent path) (fs/path "."))
        _ (fs/create-dirs parent)
        tmp (fs/create-temp-file {:dir parent
                                  :prefix (str "." (fs/file-name path) "-")
                                  :suffix ".tmp"})]
    (try
      (let [bytes (.getBytes content StandardCharsets/UTF_8)
            opts (into-array OpenOption [StandardOpenOption/WRITE
                                         StandardOpenOption/TRUNCATE_EXISTING])]
        (with-open [ch (FileChannel/open tmp opts)]
          (.write ch (ByteBuffer/wrap bytes))
          (.force ch true)))
      (Files/setPosixFilePermissions tmp (PosixFilePermissions/fromString "rw-------"))
      (Files/move tmp path (into-array java.nio.file.CopyOption
                                       [StandardCopyOption/REPLACE_EXISTING
                                        StandardCopyOption/ATOMIC_MOVE]))
      (finally
        (fs/delete-if-exists tmp)))))

(defn merge-file!
  [{:keys [file settings delete-paths]}]
  (let [path (fs/path file)
        parent (or (fs/parent path) (fs/path "."))
        _ (fs/create-dirs parent)
        lock-path (fs/path parent (str "." (fs/file-name path) ".lock"))
        lock-opts (into-array OpenOption [StandardOpenOption/CREATE
                                          StandardOpenOption/WRITE])]
    (with-open [lock-ch (FileChannel/open lock-path lock-opts)
                _lock (.lock lock-ch)]
      (let [existed? (fs/exists? path)
            raw (when existed? (str/trim (slurp (str path))))
            original (if (str/blank? raw)
                       {}
                       (let [parsed (json/parse-string (strip-jsonc-comments raw) false)]
                         (if (map? parsed)
                           parsed
                           (throw (ex-info (str file " must contain a JSON object") {})))))
            updated (apply-changes original settings delete-paths)]
        (when (or (not existed?) (not= updated original))
          (write-atomic! path (str (json/generate-string updated {:pretty true}) "\n"))
          true)))))

(defn parse-args [args]
  (loop [xs args
         opts {:delete-paths []}]
    (if (empty? xs)
      opts
      (let [[flag val & more] xs]
        (case flag
          "--file" (recur more (assoc opts :file val))
          "--settings" (recur more (assoc opts :settings (json/parse-string val false)))
          "--delete" (recur more (update opts :delete-paths conj (str/split val #"\.")))
          (throw (ex-info (str "Unknown argument: " flag) {:args args})))))))

(defn -main [& args]
  (let [{:keys [file settings] :as opts} (parse-args args)]
    (when-not (and file (map? settings))
      (binding [*out* *err*]
        (println "usage: merge-json --file PATH --settings JSON [--delete key.path ...]"))
      (System/exit 2))
    (try
      (merge-file! opts)
      (catch Exception e
        (binding [*out* *err*]
          (println (str "merge-json: " (ex-message e))))
        (System/exit 1)))))

(when (= *file* (System/getProperty "babashka.file"))
  (apply -main *command-line-args*))
