(ns disk-digest
  (:require [babashka.fs :as fs]
            [babashka.process :as p]
            [cheshire.core :as json]
            [clojure.string :as str])
  (:import [java.nio.file Files StandardCopyOption]))

(defn- non-nil-map [m]
  (into {} (remove (comp nil? val) m)))

(defn normalize-drive
  "Reduce one `smartctl -j -x` map to the fields reported and diffed weekly."
  [d]
  (let [attrs (into {} (map (fn [a] [(str (:id a)) a]))
                    (get-in d [:ata_smart_attributes :table]))
        stats (into {} (for [page (get-in d [:ata_device_statistics :pages])
                             entry (:table page)]
                         [(:name entry) (:value entry)]))
        nvme (:nvme_smart_health_information_log d)
        block (or (:logical_block_size d) 512)
        ssd? (or (= "nvme" (get-in d [:device :type]))
                 (= 0 (:rotation_rate d)))
        raw-dev (or (get-in d [:device :name])
                    (last (get-in d [:smartctl :argv]))
                    "?")
        ata-wear-attr (or (get attrs "177") (get attrs "231") (get attrs "233"))
        wear (when ssd?
               (or (:percentage_used nvme)
                   (get stats "Percentage Used Endurance Indicator")
                   (when-let [v (:value ata-wear-attr)] (- 100 v))))
        written (when ssd?
                  (or (when-let [u (:data_units_written nvme)] (* u 512000))
                      (when-let [s (or (get stats "Logical Sectors Written")
                                       (get-in attrs ["241" :raw :value]))]
                        (* s block))))
        ata-test (first (or (get-in d [:ata_smart_self_test_log :extended :table])
                            (get-in d [:ata_smart_self_test_log :standard :table])))
        nvme-test (first (get-in d [:nvme_self_test_log :table]))
        self-test (cond
                    ata-test {:type (get-in ata-test [:type :string])
                              :passed (get-in ata-test [:status :passed])
                              :hours (:lifetime_hours ata-test)}
                    nvme-test {:type (get-in nvme-test [:self_test_code :string])
                               :passed (= 0 (get-in nvme-test [:self_test_result :value]))
                               :hours (:power_on_hours nvme-test)}
                    :else nil)
        err-log (or (get-in d [:ata_smart_error_log :extended])
                    (get-in d [:ata_smart_error_log :summary]))
        counters (non-nil-map
                  {"reallocated" (get-in attrs ["5" :raw :value])
                   "pending" (get-in attrs ["197" :raw :value])
                   "uncorrectable" (get-in attrs ["198" :raw :value])
                   "reported uncorrectable" (get-in attrs ["187" :raw :value])
                   "CRC errors" (get-in attrs ["199" :raw :value])
                   "logged errors" (:count err-log)
                   "media errors" (:media_errors nvme)})]
    {:dev (str/replace-first raw-dev #"^/dev/" "")
     :model (:model_name d)
     :serial (:serial_number d)
     :passed (get-in d [:smart_status :passed])
     :temp (get-in d [:temperature :current])
     :hours (get-in d [:power_on_time :hours])
     :wear wear
     :written written
     :test self-test
     :counters counters}))

(defn format-size [bytes]
  (if (>= bytes 1e12)
    (let [tenths (Math/round (/ (double bytes) 1e11))]
      (if (zero? (mod tenths 10))
        (str (quot tenths 10) " TB")
        (str (/ (double tenths) 10.0) " TB")))
    (str (Math/round (/ (double bytes) 1e9)) " GB")))

(defn format-ago [hours]
  (if (>= hours 48)
    (str (long (Math/floor (/ (double hours) 24.0))) "d ago")
    (str (long hours) "h ago")))

(defn- format-pool [pool-name pool usage now-sec]
  (let [scan (or (:scan_stats pool) {})
        scan-state (:state scan)
        scan-fn (when-let [f (:function scan)] (str/lower-case f))
        scan-errors (or (:errors scan) 0)
        high? (or (not= "ONLINE" (:state pool))
                  (pos? (or (:error_count pool) 0))
                  (pos? scan-errors))
        scan-line (case scan-state
                    "FINISHED"
                    (let [age-h (long (Math/floor (/ (double (- now-sec (:end_time scan))) 3600.0)))
                          repaired (or (:processed scan) 0)]
                      (str scan-fn " " (format-ago age-h) ", " scan-errors " errors"
                           (when (pos? repaired) (str ", " (format-size repaired) " repaired"))))
                    "SCANNING" (str scan-fn " running")
                    nil "never scrubbed"
                    (str scan-fn " " (str/lower-case scan-state)))]
    {:high high?
     :lines [(str pool-name " " (:state pool) " · "
                  (get-in usage [:capacity :value]) "% of "
                  (format-size (get-in usage [:size :value])) " used")
             (str "  " scan-line)]}))

(defn- format-drive [d prev]
  (let [prev-counters (:counters prev)
        problems (for [[k v] (:counters d)
                       :when (and (number? v) (pos? v))
                       :let [old-v (get prev-counters k v)
                             delta (- v old-v)]]
                   {:new? (pos? delta)
                    :text (str v " " k (when (pos? delta) (str " (+" delta ")")))})
        high? (boolean (or (not (true? (:passed d)))
                           (false? (get-in d [:test :passed]))
                           (some :new? problems)))
        status (cond
                 (true? (:passed d)) "ok"
                 (false? (:passed d)) "FAILING"
                 :else "unreadable")
        details (keep identity
                      [(when-let [t (:temp d)] (str t "°C"))
                       (when-let [h (:hours d)] (str h " h"))
                       (when-let [w (:wear d)]
                         (str w "% worn"
                              (when (and (:wear prev) (> w (:wear prev)))
                                (str " (+" (- w (:wear prev)) ")"))))
                       (when-let [w (:written d)]
                         (str (format-size w) " written"
                              (when-let [pw (:written prev)]
                                (str " (+" (format-size (- w pw)) ")"))))
                       (when-let [t (:test d)]
                         (let [kind (str/lower-case (first (str/split (or (:type t) "") #" ")))]
                           (str kind " test "
                                (if (false? (:passed t)) "FAILED" "ok")
                                (when (and (:hours d) (:hours t))
                                  (str " " (format-ago (- (:hours d) (:hours t))))))))])]
    {:high high?
     :lines (vec (keep identity
                       [(str (:dev d) " " (or (:model d) "?") " · " status)
                        (when (seq details) (str "  " (str/join " · " details)))
                        (when (seq problems) (str "  " (str/join ", " (map :text problems))))]))}))

(defn build-report
  [{:keys [drives zpool-status zpool-list prev now-sec]}]
  (let [prev-by-serial (into {} (keep (fn [p] (when-let [s (:serial p)] [s p])) prev))
        pools (for [[k pool] (:pools zpool-status)]
                (format-pool (name k) pool (get-in zpool-list [:pools k :properties]) now-sec))
        disks (for [d drives]
                (format-drive d (get prev-by-serial (:serial d) {})))
        high? (boolean (or (some :high pools) (some :high disks)))
        sections (keep (fn [xs] (when (seq xs) (str/join "\n" xs)))
                       [(mapcat :lines pools)
                        (mapcat :lines disks)])]
    {:high high?
     :text (str/join "\n\n" sections)}))

(defn- parse-json-cmd [& cmd]
  (let [{:keys [exit out err]} (apply p/sh {:out :string :err :string} cmd)]
    (when-not (zero? exit)
      (throw (ex-info (str (first cmd) " failed (" exit "): " (str/trim err)) {})))
    (json/parse-string out true)))

(defn- scan-drives! []
  (let [scan (parse-json-cmd "smartctl" "--scan" "-j")]
    (vec
     (for [dev (map :name (:devices scan))]
       ;; smartctl's exit status is a bitmask that stays non-zero for old logged
       ;; errors; the JSON itself carries the real health state.
       (let [{:keys [out err exit]} (p/sh {:out :string :err :string} "smartctl" "-j" "-x" dev)]
         (when (str/blank? out)
           (throw (ex-info (str "smartctl -j -x " dev " produced no output (exit " exit "): " (str/trim err)) {})))
         (normalize-drive (json/parse-string out true)))))))

(defn- read-zpool! []
  (if (fs/which "zpool")
    {:status (parse-json-cmd "zpool" "status" "-jp" "--json-int")
     :list (parse-json-cmd "zpool" "list" "-jp" "--json-int")}
    {:status {:pools {}} :list {:pools {}}}))

(defn- save-state-atomic! [state-path drives]
  (let [path (fs/path state-path)
        parent (or (fs/parent path) (fs/path "."))
        _ (fs/create-dirs parent)
        tmp (fs/create-temp-file {:dir parent :prefix ".last-" :suffix ".json"})]
    (try
      (spit (str tmp) (str (json/generate-string drives) "\n"))
      (Files/move tmp path (into-array java.nio.file.CopyOption
                                       [StandardCopyOption/REPLACE_EXISTING
                                        StandardCopyOption/ATOMIC_MOVE]))
      (finally
        (fs/delete-if-exists tmp)))))

(defn -main [& _args]
  (let [state-dir (or (System/getenv "STATE_DIRECTORY") "/var/lib/disk-digest")
        host (or (System/getenv "DISK_DIGEST_HOST") "host")
        ntfy-bin (or (System/getenv "NTFY_SEND_BIN") "ntfy-send")
        state-path (str (fs/path state-dir "last.json"))]
    (try
      (let [drives (scan-drives!)
            {:keys [status list]} (read-zpool!)
            prev (if (fs/exists? state-path)
                   (json/parse-string (slurp state-path) true)
                   [])
            ;; Restore string counter keys after keyword-parsing state JSON.
            prev-norm (mapv (fn [d]
                              (update d :counters
                                      #(into {} (map (fn [[k v]] [(name k) v]) %))))
                            prev)
            {:keys [high text]} (build-report {:drives drives
                                               :zpool-status status
                                               :zpool-list list
                                               :prev prev-norm
                                               :now-sec (quot (System/currentTimeMillis) 1000)})
            priority (if high "high" "low")
            tags (if high "warning" "floppy_disk")
            res (p/sh {:in text :err :inherit :out :inherit}
                      ntfy-bin (str host ": weekly disk report") priority tags)]
        (when-not (zero? (:exit res))
          (throw (ex-info (str "ntfy-send failed with exit " (:exit res)) {})))
        ;; Save only once the notification is out so failed weeks fold into the next delta.
        (save-state-atomic! state-path drives))
      (catch Exception e
        (binding [*out* *err*]
          (println (str "disk-digest: " (ex-message e))))
        (System/exit 1)))))

(when (= *file* (System/getProperty "babashka.file"))
  (apply -main *command-line-args*))
