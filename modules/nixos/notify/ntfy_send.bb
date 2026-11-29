(ns ntfy-send
  (:require [babashka.http-client :as http]
            [clojure.string :as str])
  (:import [java.nio.charset StandardCharsets]))

(def ^:private max-body-bytes 3800)

(defn truncate-utf8
  "Truncate string to at most max-bytes UTF-8 bytes without splitting codepoints."
  [^String s max-bytes]
  (let [bytes (.getBytes s StandardCharsets/UTF_8)]
    (if (<= (alength bytes) max-bytes)
      s
      (loop [len max-bytes]
        ;; Walk back past UTF-8 continuation bytes (10xxxxxx).
        (if (and (pos? len)
                 (= 0x80 (bit-and 0xC0 (aget bytes len))))
          (recur (dec len))
          (String. bytes 0 len StandardCharsets/UTF_8))))))

(defn read-secret-url [path]
  (let [url (str/trim (slurp path))]
    (when (str/blank? url)
      (throw (ex-info (str "ntfy URL file is empty: " path) {})))
    url))

(defn post-with-retry!
  [{:keys [url headers body retries delay-ms timeout-ms post-fn]
    :or {retries 5 delay-ms 30000 timeout-ms 30000 post-fn http/post}}]
  (loop [attempt 0]
    (let [res (try
                {:ok (post-fn url {:headers headers
                                   :body body
                                   :timeout timeout-ms
                                   :throw false})}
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
        (throw (ex-info (str "ntfy HTTP " (:status (:ok res)) ": " (:body (:ok res)))
                        {:status (:status (:ok res))}))))))

(defn -main [& args]
  (let [url-file (System/getenv "NTFY_URL_FILE")]
    (when (or (str/blank? url-file) (< (count args) 1))
      (binding [*out* *err*]
        (println "usage: NTFY_URL_FILE=PATH ntfy-send TITLE [PRIORITY] [TAGS] < MESSAGE"))
      (System/exit 2))
    (let [[title priority tags] args
          body (truncate-utf8 (slurp *in*) max-body-bytes)
          headers (cond-> {"Title" title
                           "Priority" (if (str/blank? priority) "default" priority)}
                    (not (str/blank? tags)) (assoc "Tags" tags))]
      (try
        (post-with-retry! {:url (read-secret-url url-file)
                           :headers headers
                           :body body})
        (catch Exception e
          (binding [*out* *err*]
            (println (str "ntfy-send: " (ex-message e))))
          (System/exit 1))))))

(when (= *file* (System/getProperty "babashka.file"))
  (apply -main *command-line-args*))
