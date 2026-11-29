(ns test-disk-digest
  (:require [clojure.string :as str]
            [clojure.test :refer [deftest is run-tests]]
            [disk-digest :as dd]))

(deftest normalizes-nvme-and-ata-drives
  (let [nvme (dd/normalize-drive
              {:device {:name "/dev/nvme0" :type "nvme"}
               :model_name "CT1000P3"
               :serial_number "NVME1"
               :smart_status {:passed true}
               :temperature {:current 38}
               :power_on_time {:hours 1200}
               :nvme_smart_health_information_log {:percentage_used 4
                                                   :data_units_written 2000000
                                                   :media_errors 0}
               :nvme_self_test_log {:table [{:self_test_code {:string "Short"}
                                             :self_test_result {:value 0}
                                             :power_on_hours 1190}]}})
        hdd (dd/normalize-drive
             {:device {:name "/dev/sda" :type "sat"}
              :rotation_rate 5400
              :model_name "WD80EFPX"
              :serial_number "HDD1"
              :smart_status {:passed true}
              :temperature {:current 34}
              :power_on_time {:hours 5000}
              :ata_smart_attributes {:table [{:id 5 :value 100 :raw {:value 0}}
                                             {:id 197 :value 100 :raw {:value 2}}]}
              :ata_smart_self_test_log {:standard {:table [{:type {:string "Short offline"}
                                                            :status {:passed true}
                                                            :lifetime_hours 4990}]}}})]
    (is (= "nvme0" (:dev nvme)))
    (is (= 4 (:wear nvme)))
    (is (= 1024000000000 (:written nvme)))
    (is (= {"media errors" 0} (:counters nvme)))
    (is (true? (get-in nvme [:test :passed])))
    (is (= "sda" (:dev hdd)))
    (is (nil? (:wear hdd)))
    (is (= {"reallocated" 0 "pending" 2} (:counters hdd)))))

(deftest report-only-escalates-on-new-errors-or-failures
  (let [drive {:dev "sda" :model "WD80" :serial "S1" :passed true
               :temp 35 :hours 1000 :wear nil :written nil
               :test {:type "Short offline" :passed true :hours 995}
               :counters {"pending" 2}}
        healthy-pool {:pools {:tank {:state "ONLINE"
                                     :error_count 0
                                     :scan_stats {:state "FINISHED"
                                                  :function "SCRUB"
                                                  :end_time 100000
                                                  :errors 0
                                                  :processed 0}}}}
        pool-list {:pools {:tank {:properties {:capacity {:value 45}
                                               :size {:value 8000000000000}}}}}
        ;; Unchanged counter -> stays low priority.
        same (dd/build-report {:drives [drive]
                               :zpool-status healthy-pool
                               :zpool-list pool-list
                               :prev [drive]
                               :now-sec (+ 100000 (* 3600 72))})
        ;; Growing counter -> escalates to high priority with delta.
        grew (dd/build-report {:drives [(assoc-in drive [:counters "pending"] 5)]
                               :zpool-status healthy-pool
                               :zpool-list pool-list
                               :prev [drive]
                               :now-sec (+ 100000 (* 3600 72))})
        ;; Degraded pool -> escalates to high priority.
        degraded (dd/build-report {:drives [(assoc-in drive [:counters "pending"] 0)]
                                   :zpool-status (assoc-in healthy-pool [:pools :tank :state] "DEGRADED")
                                   :zpool-list pool-list
                                   :prev [drive]
                                   :now-sec (+ 100000 (* 3600 72))})]
    (is (false? (:high same)))
    (is (str/includes? (:text same) "2 pending"))
    (is (not (str/includes? (:text same) "(+")))
    (is (str/includes? (:text same) "scrub 3d ago, 0 errors"))
    (is (true? (:high grew)))
    (is (str/includes? (:text grew) "5 pending (+3)"))
    (is (true? (:high degraded)))))

(let [{:keys [fail error]} (run-tests 'test-disk-digest)]
  (when (pos? (+ fail error))
    (System/exit 1)))
