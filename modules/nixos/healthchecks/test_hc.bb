(ns test-hc
  (:require [babashka.fs :as fs]
            [cheshire.core :as json]
            [clojure.test :refer [deftest is run-tests]]
            [hc :as hc]))

(deftest builds-ping-urls
  (is (= "https://hc-ping.com/abc/adam-heartbeat?create=1"
         (hc/ping-url "abc" "adam-heartbeat" nil)))
  (is (= "https://hc-ping.com/abc/adam-upgrade/start?create=1"
         (hc/ping-url "abc" "adam-upgrade" "start")))
  (is (= "https://hc-ping.com/abc/adam-upgrade/fail?create=1"
         (hc/ping-url "abc" "adam-upgrade" "fail"))))

(deftest provisions-all-checks-with-header
  (let [dir (fs/create-temp-dir {:prefix "hc-test-"})
        key-file (str (fs/path dir "api.key"))
        checks-file (str (fs/path dir "checks.json"))
        calls (atom [])]
    (try
      (spit key-file "secret-api-key\n")
      (spit checks-file (json/generate-string [{:slug "a" :schedule "*:0/5" :grace 900}
                                               {:slug "b" :schedule "Sun 03:00" :grace 10800}]))
      (hc/do-provision! {:api-key-file key-file
                         :checks-file checks-file
                         :post-fn (fn [url opts]
                                    (swap! calls conj [url opts])
                                    {:status 200 :body "{}"})})
      (is (= 2 (count @calls)))
      (is (= "secret-api-key" (get-in (first @calls) [1 :headers "X-Api-Key"])))
      (is (= "a" (:slug (json/parse-string (get-in (first @calls) [1 :body]) true))))
      (finally
        (fs/delete-tree dir)))))

(deftest rejects-empty-secret-file
  (let [dir (fs/create-temp-dir {:prefix "hc-test-"})
        key-file (str (fs/path dir "empty.key"))]
    (try
      (spit key-file "  \n")
      (is (thrown? Exception (hc/read-secret key-file)))
      (finally
        (fs/delete-tree dir)))))

(let [{:keys [fail error]} (run-tests 'test-hc)]
  (when (pos? (+ fail error))
    (System/exit 1)))
