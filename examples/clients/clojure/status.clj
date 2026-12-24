;; Secure VPN Panel — Clojure API client example (health + status check).
;; JDK stdlib only (java.net.http interop). Usage:
;;   SVP_AGENT_URL=https://vpn.example.com SVP_AGENT_TOKEN=... clojure -M status.clj
(ns status
  (:import [java.net URI]
           [java.net.http HttpClient HttpRequest HttpResponse$BodyHandlers]
           [java.time Duration]))

(defn- get-json [^HttpClient client url token]
  (try
    (let [builder (-> (HttpRequest/newBuilder (URI/create url))
                      (.timeout (Duration/ofSeconds 15))
                      (.GET))
          builder (if token
                    (.header builder "Authorization" (str "Bearer " token))
                    builder)
          resp (.send client (.build builder) (HttpResponse$BodyHandlers/ofString))]
      (println url "-> HTTP" (.statusCode resp))
      (println (.body resp))
      (= 200 (.statusCode resp)))
    (catch Exception e
      (binding [*out* *err*]
        (println "request failed for" url ":" (.getMessage e)))
      false)))

(let [base (let [u (or (System/getenv "SVP_AGENT_URL") "http://127.0.0.1:8787")]
             (if (.endsWith u "/") (subs u 0 (dec (count u))) u))
      token (or (System/getenv "SVP_AGENT_TOKEN") "")
      client (-> (HttpClient/newBuilder)
                 (.connectTimeout (Duration/ofSeconds 15))
                 (.build))
      ok-health (get-json client (str base "/api/health") nil)
      ok-status (get-json client (str base "/api/status") token)]
  (System/exit (if (and ok-health ok-status) 0 1)))
