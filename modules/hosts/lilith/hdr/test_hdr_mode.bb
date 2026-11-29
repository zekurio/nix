(ns test-hdr-mode
  (:require [babashka.fs :as fs]
            [clojure.test :refer [deftest is run-tests]]
            [hdr-mode :as hm]))

(defn- with-state [f]
  (let [dir (fs/create-temp-dir {:prefix "hdr-test-"})]
    (try
      (f (str (fs/path dir "hyprland" "hdr")))
      (finally
        (fs/delete-tree dir)))))

(deftest toggles-and-skips-noop-reloads
  (with-state
    (fn [state]
      (let [reloads (atom 0)
            reload #(do (swap! reloads inc) true)]
        (is (= {:out "off" :exit 0} (hm/apply-action! {:state-file state :action "status" :reload-fn reload})))
        (is (= {:exit 0} (hm/apply-action! {:state-file state :action "off" :reload-fn reload})))
        (is (= 0 @reloads))
        (is (= {:exit 0} (hm/apply-action! {:state-file state :action "on" :reload-fn reload})))
        (is (= 1 @reloads))
        (is (= {:out "on" :exit 0} (hm/apply-action! {:state-file state :action "status" :reload-fn reload})))
        (is (= {:exit 0} (hm/apply-action! {:state-file state :action "on" :reload-fn reload})))
        (is (= 1 @reloads))
        (is (= {:exit 0} (hm/apply-action! {:state-file state :action "toggle" :reload-fn reload})))
        (is (= 2 @reloads))
        (is (= {:out "off" :exit 0} (hm/apply-action! {:state-file state :action "status" :reload-fn reload})))))))

(deftest rolls-back-state-if-reload-fails
  (with-state
    (fn [state]
      (let [res (hm/apply-action! {:state-file state :action "on" :reload-fn (constantly false)})]
        (is (= 1 (:exit res)))
        (is (not (fs/exists? state)))))))

(let [{:keys [fail error]} (run-tests 'test-hdr-mode)]
  (when (pos? (+ fail error))
    (System/exit 1)))
