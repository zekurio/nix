(ns test-aurral-provision
  (:require [aurral-provision :as ap]
            [babashka.fs :as fs]
            [cheshire.core :as json]
            [clojure.string :as str]
            [clojure.test :refer [deftest is run-tests]]))

(defn- with-creds [f]
  (let [dir (fs/create-temp-dir {:prefix "aurral-test-"})]
    (try
      (doseq [[k v] {"admin_password" "pw\r\n"
                     "aurral_api_key" "ak\n"
                     "slskd_api_key" "sk\n"
                     "prowlarr_api_key" "pk\n"
                     "sabnzbd_api_key" "sbk\n"}]
        (spit (str (fs/path dir k)) v))
      (f (str dir))
      (finally
        (fs/delete-tree dir)))))

(deftest runs-onboarding-and-settings-when-required
  (with-creds
    (fn [creds]
      (let [posts (atom [])]
        (ap/provision!
         {:api "http://127.0.0.1:3001/api"
          :creds-dir creds
          :admin-user "zekurio"
          :music-dir "/tank/media/music"
          :slskd-url "http://127.0.0.1:5030/slskd"
          :prowlarr-url "http://127.0.0.1:9696/prowlarr"
          :sabnzbd-url "http://127.0.0.1:6789/sabnzbd"
          :sabnzbd-category "aurral"
          :get-fn (fn [url _]
                    (cond
                      (str/ends-with? url "/health/live") {:status 200 :body "ok"}
                      (str/ends-with? url "/health/bootstrap") {:status 200 :body "{\"onboardingRequired\":true}"}))
          :post-fn (fn [url opts]
                     (swap! posts conj [url opts])
                     {:status 200 :body "{}"})})
        (is (= 2 (count @posts)))
        (let [[url opts] (first @posts)
              body (json/parse-string (:body opts) true)]
          (is (str/ends-with? url "/onboarding/complete"))
          (is (= "pw" (:authPassword body))))
        (let [[url opts] (second @posts)
              body (json/parse-string (:body opts) true)]
          (is (str/ends-with? url "/settings"))
          (is (= "ak" (get-in opts [:headers "X-Api-Key"])))
          (is (= "sbk" (get-in body [:integrations :sabnzbd :apiKey]))))))))

(deftest fails-hard-if-bootstrap-endpoint-errors
  (with-creds
    (fn [creds]
      (let [posts (atom [])]
        (is (thrown? Exception
                     (ap/provision!
                      {:api "http://127.0.0.1:3001/api"
                       :creds-dir creds
                       :admin-user "zekurio"
                       :music-dir "/tank/media/music"
                       :slskd-url "http://127.0.0.1:5030/slskd"
                       :prowlarr-url "http://127.0.0.1:9696/prowlarr"
                       :sabnzbd-url "http://127.0.0.1:6789/sabnzbd"
                       :sabnzbd-category "aurral"
                       :get-fn (fn [url _]
                                 (if (str/ends-with? url "/health/live")
                                   {:status 200 :body "ok"}
                                   {:status 503 :body "down"}))
                       :post-fn (fn [url opts]
                                  (swap! posts conj [url opts])
                                  {:status 200 :body "{}"})})))
        (is (empty? @posts))))))

(let [{:keys [fail error]} (run-tests 'test-aurral-provision)]
  (when (pos? (+ fail error))
    (System/exit 1)))
