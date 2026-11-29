(ns test-merge-json
  (:require [babashka.fs :as fs]
            [cheshire.core :as json]
            [clojure.test :refer [deftest is run-tests]]
            [merge-json :as mj])
  (:import [java.nio.file Files]
           [java.nio.file.attribute PosixFilePermissions]))

(defn- with-temp-dir [f]
  (let [dir (fs/create-temp-dir {:prefix "merge-json-test-"})]
    (try
      (f dir)
      (finally
        (fs/delete-tree dir)))))

(deftest creates-missing-file-with-0600-perms
  (with-temp-dir
    (fn [dir]
      (let [target (str (fs/path dir "sub" "settings.json"))]
        (is (true? (mj/merge-file! {:file target
                                    :settings {"update" "disable"}
                                    :delete-paths []})))
        (is (= {"update" "disable"} (json/parse-string (slurp target) false)))
        (is (= "rw-------"
               (PosixFilePermissions/toString
                (Files/getPosixFilePermissions (fs/path target) (make-array java.nio.file.LinkOption 0)))))))))

(deftest deep-merges-preserves-user-keys-and-deletes-nested-paths
  (with-temp-dir
    (fn [dir]
      (let [target (str (fs/path dir "settings.json"))]
        (spit target (json/generate-string
                      {"theme" "dark"
                       "autoupdate" true
                       "providerInstances"
                       {"pi" {"driver" "pi"}
                        "opencode" {"driver" "opencode" "custom" 42}}}))
        (mj/merge-file!
         {:file target
          :settings {"enableProviderUpdateChecks" false
                     "providerInstances"
                     {"opencode" {"enabled" true "config" {"binaryPath" "opencode2"}}}}
          :delete-paths [["autoupdate"] ["providerInstances" "pi"]]})
        (is (= {"theme" "dark"
                "enableProviderUpdateChecks" false
                "providerInstances"
                {"opencode" {"driver" "opencode"
                             "custom" 42
                             "enabled" true
                             "config" {"binaryPath" "opencode2"}}}}
               (json/parse-string (slurp target) false)))))))

(deftest skips-write-when-unchanged
  (with-temp-dir
    (fn [dir]
      (let [target (str (fs/path dir "settings.json"))]
        (mj/merge-file! {:file target :settings {"a" 1} :delete-paths []})
        (is (nil? (mj/merge-file! {:file target :settings {"a" 1} :delete-paths []})))))))

(deftest handles-jsonc-comments
  (with-temp-dir
    (fn [dir]
      (let [target (str (fs/path dir "opencode.json"))]
        (spit target "// leading comment\n{\n  /* block */ \"url\": \"https://example.com//keep\",\n  \"autoupdate\": false\n}\n")
        (mj/merge-file! {:file target :settings {"update" "disable"} :delete-paths [["autoupdate"]]})
        (is (= {"url" "https://example.com//keep" "update" "disable"}
               (json/parse-string (slurp target) false)))))))

(deftest rejects-invalid-json
  (with-temp-dir
    (fn [dir]
      (let [target (str (fs/path dir "bad.json"))]
        (spit target "{not valid json")
        (is (thrown? Exception
                     (mj/merge-file! {:file target :settings {"a" 1} :delete-paths []})))))))

(let [{:keys [fail error]} (run-tests 'test-merge-json)]
  (when (pos? (+ fail error))
    (System/exit 1)))
