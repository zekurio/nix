(ns hc
  (:require [babashka.http-client :as http]
            [babashka.process :as p]
            [cheshire.core :as json]
            [clojure.string :as str]))

(defn read-secret [path]
  (let [v (str/trim (slurp path))]
    (when (str/blank? v)
      (throw (ex-info (str "Secret file is empty: " path) {})))
    v))

(defn ping-url [ping-key slug action]
  (str "https://hc-ping.com/" ping-key "/" slug
       (when (and action (not (str/blank? action))) (str "/" action))
       "?create=1"))

(defn request-with-retry!
  [{:keys [url headers body retries delay-ms timeout-ms post-fn]
    :or {retries 3 delay-ms 2000 timeout-ms 10000 post-fn http/post}}]
  (loop [attempt 0]
    (let [res (try
                {:ok (post-fn url (cond-> {:timeout timeout-ms :throw false}
                                    (seq headers) (assoc :headers headers)
                                    (some? body) (assoc :body body)))}
                (catch Exception e
                  {:err e}))]
      (cond
        (and (:ok res) (<= 200 (:status (:ok res)) 299))
        (:ok res)

        (< attempt retries)
        (do
          (Thread/sleep delay-ms)
          (recur (inc attempt)))

        (:err res)
        (throw (:err res))

        :else
        (throw (ex-info (str "healthchecks HTTP " (:status (:ok res)) ": " (:body (:ok res)))
                        {:status (:status (:ok res))}))))))

(defn do-ping! [{:keys [key-file slug action body post-fn]}]
  (let [url (ping-url (read-secret key-file) slug action)]
    (request-with-retry! (cond-> {:url url :body (or body "")}
                           post-fn (assoc :post-fn post-fn)))))

(defn do-result! [{:keys [key-file slug service-result invocation-id]}]
  (if (= "success" service-result)
    (do-ping! {:key-file key-file :slug slug :action nil :body ""})
    (let [logs (if (str/blank? invocation-id)
                 ""
                 (:out (p/sh {:out :string :err :string}
                             "journalctl" "--output" "cat" "--lines" "100"
                             (str "_SYSTEMD_INVOCATION_ID=" invocation-id))))]
      (do-ping! {:key-file key-file :slug slug :action "fail" :body logs}))))

(defn do-provision! [{:keys [api-key-file checks-file post-fn]}]
  (let [api-key (read-secret api-key-file)
        checks (json/parse-string (slurp checks-file) true)]
    (doseq [check checks]
      (request-with-retry!
       (cond-> {:url "https://healthchecks.io/api/v3/checks/"
                :headers {"X-Api-Key" api-key
                          "Content-Type" "application/json"}
                :body (json/generate-string check)}
         post-fn (assoc :post-fn post-fn))))))

(defn -main [& args]
  (let [[cmd & rest-args] args]
    (try
      (case cmd
        "ping"
        (let [[key-file slug action] rest-args]
          (when-not (and key-file slug)
            (throw (ex-info "usage: hc ping KEY_FILE SLUG [start|fail]" {})))
          (let [body (if (some? (System/console)) "" (slurp *in*))]
            (do-ping! {:key-file key-file :slug slug :action action :body body})))

        "result"
        (let [[key-file slug] rest-args]
          (when-not (and key-file slug)
            (throw (ex-info "usage: hc result KEY_FILE SLUG" {})))
          (do-result! {:key-file key-file
                       :slug slug
                       :service-result (System/getenv "SERVICE_RESULT")
                       :invocation-id (System/getenv "INVOCATION_ID")}))

        "provision"
        (let [[api-key-file checks-file] rest-args]
          (when-not (and api-key-file checks-file)
            (throw (ex-info "usage: hc provision API_KEY_FILE CHECKS_JSON" {})))
          (do-provision! {:api-key-file api-key-file :checks-file checks-file}))

        (do
          (binding [*out* *err*]
            (println "usage: hc ping|result|provision ..."))
          (System/exit 2)))
      (catch Exception e
        (binding [*out* *err*]
          (println (str "hc: " (ex-message e))))
        (System/exit 1)))))

(when (= *file* (System/getProperty "babashka.file"))
  (apply -main *command-line-args*))
