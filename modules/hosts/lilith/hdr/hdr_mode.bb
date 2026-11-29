(ns hdr-mode
  (:require [babashka.fs :as fs]
            [babashka.process :as p]
            [clojure.string :as str]))

(defn- write-state! [state-file enabled?]
  (if enabled?
    (do
      (when-let [parent (fs/parent state-file)]
        (fs/create-dirs parent))
      (when-not (fs/exists? state-file)
        (fs/create-file state-file)))
    (fs/delete-if-exists state-file)))

(defn apply-action!
  [{:keys [state-file action reload-fn]
    :or {reload-fn #(zero? (:exit (p/sh {:out :inherit :err :inherit} "hyprctl" "reload")))}}]
  (let [currently-on? (fs/exists? state-file)]
    (case action
      "status"
      {:out (if currently-on? "on" "off") :exit 0}

      ("on" "off" "toggle")
      (let [target-on? (case action
                         "on" true
                         "off" false
                         "toggle" (not currently-on?))]
        (if (= target-on? currently-on?)
          {:exit 0}
          (do
            (write-state! state-file target-on?)
            (if (reload-fn)
              {:exit 0}
              (do
                ;; Roll back the state file so status and Hyprland never drift.
                (write-state! state-file currently-on?)
                {:err "hdr-mode: hyprctl reload failed; restored previous state"
                 :exit 1})))))

      {:err "usage: hdr-mode [status|on|off|toggle]" :exit 2})))

(defn -main [& args]
  (when (> (count args) 1)
    (binding [*out* *err*]
      (println "usage: hdr-mode [status|on|off|toggle]"))
    (System/exit 2))
  (let [state-file (System/getenv "HDR_STATE_FILE")]
    (when (str/blank? state-file)
      (binding [*out* *err*]
        (println "hdr-mode: HDR_STATE_FILE is not set"))
      (System/exit 2))
    (let [{:keys [out err exit]} (apply-action! {:state-file state-file
                                                 :action (or (first args) "status")})]
      (when out (println out))
      (when err (binding [*out* *err*] (println err)))
      (System/exit exit))))

(when (= *file* (System/getProperty "babashka.file"))
  (apply -main *command-line-args*))
