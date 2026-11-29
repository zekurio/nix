(ns aurral-provision
  (:require [babashka.fs :as fs]
            [babashka.http-client :as http]
            [cheshire.core :as json]
            [clojure.string :as str]))

(defn read-cred [creds-dir name]
  (let [path (str (fs/path creds-dir name))
        v (str/trim (slurp path))]
    (when (str/blank? v)
      (throw (ex-info (str "Credential is empty: " name) {})))
    v))

(defn wait-until-live!
  [{:keys [api max-attempts delay-ms timeout-ms get-fn]
    :or {max-attempts 150 delay-ms 2000 timeout-ms 5000 get-fn http/get}}]
  (loop [attempt 1]
    (let [ok? (try
                (let [{:keys [status]} (get-fn (str api "/health/live")
                                               {:timeout timeout-ms :throw false})]
                  (<= 200 status 299))
                (catch Exception _
                  false))]
      (cond
        ok? true
        (< attempt max-attempts) (do (Thread/sleep delay-ms) (recur (inc attempt)))
        :else (throw (ex-info (str "Aurral did not become healthy at " api "/health/live") {}))))))

(defn- check-ok! [res label]
  (when-not (<= 200 (:status res) 299)
    (throw (ex-info (str label " failed with HTTP " (:status res) ": " (:body res))
                    {:status (:status res)})))
  res)

(defn provision!
  [{:keys [api creds-dir admin-user music-dir slskd-url prowlarr-url sabnzbd-url sabnzbd-category
           get-fn post-fn timeout-ms]
    :or {get-fn http/get post-fn http/post timeout-ms 15000}}]
  (wait-until-live! {:api api :get-fn get-fn})

  ;; Never swallow errors on the bootstrap probe: until onboarding completes,
  ;; Aurral serves its API without authentication.
  (let [bootstrap (-> (get-fn (str api "/health/bootstrap") {:timeout timeout-ms :throw false})
                      (check-ok! "GET /health/bootstrap")
                      :body
                      (json/parse-string true))]
    (when (true? (:onboardingRequired bootstrap))
      (-> (post-fn (str api "/onboarding/complete")
                   {:timeout timeout-ms
                    :throw false
                    :headers {"Content-Type" "application/json"}
                    :body (json/generate-string
                           {:authUser admin-user
                            :authPassword (read-cred creds-dir "admin_password")
                            :downloadFolderPath music-dir
                            :security {:localNetworkBypass {:enabled false}}})})
          (check-ok! "POST /onboarding/complete"))))

  ;; Each integration merges into stored state so UI priorities/indexers survive.
  (-> (post-fn (str api "/settings")
               {:timeout timeout-ms
                :throw false
                :headers {"Content-Type" "application/json"
                          "X-Api-Key" (read-cred creds-dir "aurral_api_key")}
                :body (json/generate-string
                       {:integrations
                        {:slskd {:enabled true
                                 :url slskd-url
                                 :apiKey (read-cred creds-dir "slskd_api_key")}
                         :prowlarr {:enabled true
                                    :url prowlarr-url
                                    :apiKey (read-cred creds-dir "prowlarr_api_key")}
                         :sabnzbd {:enabled true
                                   :url sabnzbd-url
                                   :apiKey (read-cred creds-dir "sabnzbd_api_key")
                                   :category sabnzbd-category}}})})
      (check-ok! "POST /settings")))

(defn -main [& args]
  (let [[config-file] args
        creds-dir (System/getenv "CREDENTIALS_DIRECTORY")]
    (when (or (str/blank? config-file) (str/blank? creds-dir))
      (binding [*out* *err*]
        (println "usage: CREDENTIALS_DIRECTORY=DIR aurral-provision CONFIG_JSON"))
      (System/exit 2))
    (try
      (let [cfg (json/parse-string (slurp config-file) true)]
        (provision! (assoc cfg :creds-dir creds-dir)))
      (catch Exception e
        (binding [*out* *err*]
          (println (str "aurral-provision: " (ex-message e))))
        (System/exit 1)))))

(when (= *file* (System/getProperty "babashka.file"))
  (apply -main *command-line-args*))
