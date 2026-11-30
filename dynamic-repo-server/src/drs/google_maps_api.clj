(ns drs.google-maps-api
  (:require [clj-http.lite.client :as client]
            [clojure.java.io :as io]
            [cheshire.core :as json])
  (:import [javax.imageio ImageIO]
           [java.awt Graphics2D Color]
           [java.io ByteArrayOutputStream]
           [java.awt.geom AffineTransform]
           [java.awt.image BufferedImage]))

(def maps-api-key (atom (System/getenv "GOOGLE_MAPS_API_KEY")))

(defn get-elevation*
  [lat lng]
  ;; https://maps.googleapis.com/maps/api/elevation/json
  ;; ?locations=39.7391536%2C-104.9847034
  ;; &key=YOUR_API_KEY
  (-> "https://maps.googleapis.com/maps/api/elevation/json"
      (client/get
       {:as :byte-array
        :query-params {:locations (str lat "," lng)
                       :key @maps-api-key}})
      :body
      io/input-stream
      io/reader
      json/parse-stream))


(defn get-elevation
  [lat lng]
  (let [{:strs [status results]} (get-elevation* lat lng)
        [r & more]               results]
    (cond
      (not= "OK" status) (throw (ex-info "Bad status" {:status status}))
      (some? more)       (throw (ex-info "Multiple results" {:r r :more more}))
      :else              r)))

(defn get-timezone
  "Time zone at lat,lng as {:id \"America/New_York\" :utc_offset -18000}:
  seconds east of UTC in standard time, DST not included. nil if it can't be
  looked up: the pilot's download must not fail for this.
  Needs the Time Zone API enabled for the key."
  [lat lng]
  (try
    (let [{:strs [status rawOffset timeZoneId errorMessage]}
          (-> "https://maps.googleapis.com/maps/api/timezone/json"
              (client/get
               {:as :byte-array
                :conn-timeout 5000
                :socket-timeout 5000
                :query-params {:location  (str lat "," lng)
                               :timestamp (quot (System/currentTimeMillis) 1000)
                               :key       @maps-api-key}})
              :body
              io/input-stream
              io/reader
              json/parse-stream)]
      (if (= "OK" status)
        {:id timeZoneId :utc_offset rawOffset}
        (println "Time zone lookup failed:" status errorMessage)))
    (catch Exception e
      (println "Time zone lookup failed:" (.getName (class e))))))

(defn get-image
  [params]
  (client/get
   "https://maps.googleapis.com/maps/api/staticmap"
   {:as :byte-array
    :query-params (assoc params :key @maps-api-key)}))

(def tile-cache-max-entries 128)

(defonce tile-cache
  (proxy [java.util.LinkedHashMap] [16 (float 0.75) true]
    (removeEldestEntry [_]
      (> (.size ^java.util.Map this) tile-cache-max-entries))))

(defn get-image-cached
  [params]
  (let [^java.util.Map cache tile-cache
        d (locking cache
            (or (.get cache params)
                (let [d (delay (:body (get-image params)))]
                  (.put cache params d)
                  d)))]
    (try
      @d
      (catch Exception e
        (locking cache
          (when (identical? d (.get cache params))
            (.remove cache params)))
        (throw e)))))


(defn meters-per-pixel
  [zoom lat]
  (/ (* 156543.03392 (Math/cos (Math/toRadians lat)))
     (bit-shift-left 1 zoom)))

(defn get-rotated-small-image
  [{:keys [lat lng heading zoom out-width out-height]}]
  (let [out-im (BufferedImage. out-width out-height BufferedImage/TYPE_INT_ARGB)
        zoom-for-google (int (Math/floor zoom))
        sf (Math/pow 2 (- zoom zoom-for-google ))
        map-im (-> {:center (str lat ", " lng)
                    :zoom zoom-for-google
                    :maptype "satellite"
                    :size "640x640"
                    ;; :scale 2
                    }
                   (get-image-cached)
                   (io/input-stream)
                   (ImageIO/read))
        out (ByteArrayOutputStream.)]
    (doto (.createGraphics out-im)
      (.transform (doto (AffineTransform.)
                    (.translate (/ (.getWidth out-im) 2.0)
                                (/ (.getHeight out-im) 2.0))
                    (.rotate (Math/toRadians (- heading)))
                    (.scale sf sf)
                    (.translate (- (/ (.getWidth map-im) 2.0))
                                (- (/ (.getHeight map-im) 2.0)))))
      (.setColor Color/YELLOW)
      (.setStroke (java.awt.BasicStroke. 4))
      (.drawRect 0 0 out-width out-height)
      (.drawImage map-im 0 0 nil))
    
    (ImageIO/write out-im "png" out)
    (.close out)
    (.toByteArray out)))



