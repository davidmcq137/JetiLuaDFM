(ns triangle.client.qr
  "QR code of a repository URL, for the JAFO phone app to scan.
  Used by the Maps and the InsP (Gauges) repository modals.

  Coded by Claude Code with guidance from D. McQueeney"
  (:require [rum.core :as rum]
            ["qrcode-generator" :as qrcode]))

(defn qr-data-url
  [text]
  (let [qr (qrcode 0 "M")] ;; 0: the smallest version that fits
    (.addData qr text)
    (.make qr)
    ;; 6 px per module, with the standard 4-module white margin
    (.createDataURL qr 6 24)))

(rum/defc repo-qr < rum/static
  [repo-url]
  [:div
   [:p "For the JAFO phone app, scan this code on its Fields or Instrument panels screen:"]
   [:img {:src (qr-data-url repo-url)
          :alt "QR code of the repository address"
          :style {:image-rendering "pixelated"}}]])
