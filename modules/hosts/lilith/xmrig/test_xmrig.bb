(ns test-xmrig
  (:require [babashka.fs :as fs]
            [cheshire.core :as json]
            [clojure.test :refer [deftest is run-tests]]
            [xmrig :as x]))

(defn- with-temp-dir [f]
  (let [dir (fs/create-temp-dir {:prefix "xmrig-test-"})]
    (try
      (f (str dir))
      (finally
        (fs/delete-tree dir)))))

(deftest prepare-config-preserves-algo-perf-and-recovers-corrupt-state
  (with-temp-dir
    (fn [dir]
      (let [nix-cfg (str (fs/path dir "nix.json"))
            state (str (fs/path dir "state.json"))]
        (spit nix-cfg (json/generate-string {"autosave" true "pools" [{"url" "a"}]}))
        (spit state (json/generate-string {"algo-perf" {"rx/0" 12345} "pools" [{"url" "old"}]}))
        (x/prepare-config! nix-cfg state)
        (is (= {"autosave" true "pools" [{"url" "a"}] "algo-perf" {"rx/0" 12345}}
               (json/parse-string (slurp state) false)))
        ;; Corrupt state falls back cleanly to nix config.
        (spit state "{broken")
        (x/prepare-config! nix-cfg state)
        (is (= {"autosave" true "pools" [{"url" "a"}]}
               (json/parse-string (slurp state) false)))))))

(deftest control-rejects-traversal-and-clears-markers
  (with-temp-dir
    (fn [dir]
      (let [calls (atom [])
            fake-ctl (fn [& args] (swap! calls conj (vec args)) {:exit 0 :out "inactive"})]
        (is (= 2 (:exit (x/control! {:action "stop" :target "../../etc" :runtime-dir dir :systemctl-fn fake-ctl}))))
        (is (empty? @calls))
        (spit (x/marker-path dir "xmrig-cpu.service") "")
        (is (= 0 (:exit (x/control! {:action "start" :target "cpu" :runtime-dir dir :systemctl-fn fake-ctl}))))
        (is (not (fs/exists? (x/marker-path dir "xmrig-cpu.service"))))
        (is (= [["start" "xmrig-cpu.service"]] @calls))))))

(deftest gamemode-handles-activating-and-status-defaults-unknown
  (with-temp-dir
    (fn [dir]
      (let [calls (atom [])
            fake-ctl (fn [cmd & args]
                       (swap! calls conj (into [cmd] args))
                       (case cmd
                         "is-active" (if (= (first args) "xmrig-cpu.service")
                                       {:exit 0 :out "activating\n"}
                                       {:exit 3 :out ""})
                         {:exit 0 :out ""}))]
        (x/gamemode-start! {:runtime-dir dir :systemctl-fn fake-ctl})
        (is (fs/exists? (x/marker-path dir "xmrig-cpu.service")))
        (is (not (fs/exists? (x/marker-path dir "xmrig-gpu.service"))))
        (is (= ["cpu activating 1" "gpu unknown 0"]
               (x/status-lines {:runtime-dir dir :systemctl-fn fake-ctl})))))))

(let [{:keys [fail error]} (run-tests 'test-xmrig)]
  (when (pos? (+ fail error))
    (System/exit 1)))
