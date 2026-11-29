(ns xmrig
  (:require [babashka.fs :as fs]
            [babashka.process :as p]
            [cheshire.core :as json]
            [clojure.string :as str])
  (:import [java.nio.file Files StandardCopyOption]
           [java.nio.file.attribute PosixFilePermissions]))

(def known-miners ["cpu" "gpu"])

(defn unit-name [miner]
  (str "xmrig-" miner ".service"))

(defn marker-path [runtime-dir unit]
  (str (fs/path runtime-dir (str unit ".stopped-by-gamemode"))))

(defn prepare-config!
  "Merge Nix-managed xmrig config with preserved algo-perf from state."
  [nix-config-path state-path]
  (let [base (json/parse-string (slurp nix-config-path) false)
        algo-perf (when (fs/exists? state-path)
                    (try
                      (get (json/parse-string (slurp state-path) false) "algo-perf")
                      (catch Exception e
                        (binding [*out* *err*]
                          (println (str "xmrig-prepare-config: ignoring unreadable state " state-path ": " (ex-message e))))
                        nil)))
        merged (if (some? algo-perf)
                 (assoc base "algo-perf" algo-perf)
                 base)
        target (fs/path state-path)
        parent (or (fs/parent target) (fs/path "."))
        _ (fs/create-dirs parent)
        tmp (fs/create-temp-file {:dir parent :prefix ".config-" :suffix ".json"})]
    (try
      (spit (str tmp) (str (json/generate-string merged {:pretty true}) "\n"))
      (Files/setPosixFilePermissions tmp (PosixFilePermissions/fromString "rw-------"))
      (Files/move tmp target (into-array java.nio.file.CopyOption
                                         [StandardCopyOption/REPLACE_EXISTING
                                          StandardCopyOption/ATOMIC_MOVE]))
      (finally
        (fs/delete-if-exists tmp)))))

(defn- default-systemctl [& args]
  (apply p/sh {:out :string :err :string} "systemctl" args))

(defn unit-state [systemctl-fn unit]
  (let [out (str/trim (or (:out (systemctl-fn "is-active" unit)) ""))]
    (if (str/blank? out) "unknown" out)))

(defn gamemode-start!
  [{:keys [runtime-dir systemctl-fn miners]
    :or {systemctl-fn default-systemctl miners known-miners}}]
  (doseq [m miners
          :let [unit (unit-name m)
                state (unit-state systemctl-fn unit)]]
    ;; Catch both active and activating units so a starting miner does not keep
    ;; running into a game session. Only write the marker after stop succeeds.
    (when (contains? #{"active" "activating"} state)
      (when (zero? (:exit (systemctl-fn "stop" unit)))
        (let [mp (marker-path runtime-dir unit)]
          (when-not (fs/exists? mp)
            (fs/create-file mp)))))))

(defn gamemode-end!
  [{:keys [runtime-dir systemctl-fn miners]
    :or {systemctl-fn default-systemctl miners known-miners}}]
  (doseq [m miners
          :let [unit (unit-name m)
                mp (marker-path runtime-dir unit)]]
    (when (fs/exists? mp)
      (fs/delete-if-exists mp)
      (systemctl-fn "start" "--no-block" unit))))

(defn status-lines
  [{:keys [runtime-dir systemctl-fn miners]
    :or {systemctl-fn default-systemctl miners known-miners}}]
  (mapv (fn [m]
          (let [unit (unit-name m)
                state (unit-state systemctl-fn unit)
                paused (if (fs/exists? (marker-path runtime-dir unit)) 1 0)]
            (str m " " state " " paused)))
        miners))

(defn control!
  [{:keys [action target runtime-dir systemctl-fn miners]
    :or {systemctl-fn default-systemctl miners known-miners}}]
  (let [allowed (set miners)]
    (cond
      (not (contains? #{"start" "stop"} action))
      {:err "usage: xmrig-control start|stop <miner>|all" :exit 2}

      (and (not= target "all") (not (contains? allowed target)))
      {:err (str "xmrig-control: unknown miner '" target "' (expected one of: "
                 (str/join ", " (conj (vec miners) "all")) ")")
       :exit 2}

      :else
      (let [selected (if (= target "all") miners [target])
            units (mapv unit-name selected)]
        ;; Clear gamemode markers on both manual stop and manual start so stale
        ;; markers from a crashed game never cause unexpected restarts.
        (doseq [u units]
          (fs/delete-if-exists (marker-path runtime-dir u)))
        ;; One systemctl call per unit: passing several sends EnqueueUnitJobMany,
        ;; which polkit rules cannot match by unit name.
        (let [rc (reduce (fn [acc u]
                           (let [{:keys [exit]} (systemctl-fn action u)]
                             (if (and (zero? acc) (not (zero? exit))) exit acc)))
                         0
                         units)]
          {:exit rc})))))

(defn- require-runtime-dir! []
  (let [dir (System/getenv "XDG_RUNTIME_DIR")]
    (when (str/blank? dir)
      (throw (ex-info "XDG_RUNTIME_DIR is not set" {})))
    dir))

(defn -main [& args]
  (let [[cmd & more] args]
    (try
      (case cmd
        "prepare-config"
        (let [[nix-cfg state-cfg] more]
          (when-not (and nix-cfg state-cfg)
            (throw (ex-info "usage: xmrig-helper prepare-config NIX_CONFIG STATE_CONFIG" {})))
          (prepare-config! nix-cfg state-cfg))

        "gamemode-start"
        (gamemode-start! {:runtime-dir (require-runtime-dir!)})

        "gamemode-end"
        (gamemode-end! {:runtime-dir (require-runtime-dir!)})

        "status"
        (doseq [line (status-lines {:runtime-dir (require-runtime-dir!)})]
          (println line))

        "control"
        (let [[action target & extra] more]
          (if (or (nil? action) (nil? target) (seq extra))
            (do
              (binding [*out* *err*]
                (println "usage: xmrig-control start|stop <miner>|all"))
              (System/exit 2))
            (let [{:keys [err exit]} (control! {:action action
                                                :target target
                                                :runtime-dir (require-runtime-dir!)})]
              (when err (binding [*out* *err*] (println err)))
              (System/exit exit))))

        (do
          (binding [*out* *err*]
            (println "usage: xmrig-helper prepare-config|gamemode-start|gamemode-end|status|control ..."))
          (System/exit 2)))
      (catch Exception e
        (binding [*out* *err*]
          (println (str "xmrig-helper: " (ex-message e))))
        (System/exit 1)))))

(when (= *file* (System/getProperty "babashka.file"))
  (apply -main *command-line-args*))
