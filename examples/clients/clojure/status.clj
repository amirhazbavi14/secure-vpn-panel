;; Secure VPN Panel - complete Clojure client for the agent API.
;; JDK standard library only (java.net.http interop), no deps.edn needed.
;; Subcommands: health, status, peers, logs,
;; add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
;; sub <token> [plain|clash|singbox], --help.
;; Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
;; (Bearer for /api/* except public health; never printed).
;; Run: clojure -M status.clj health
;; Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
(ns status
  (:require [clojure.string :as str])
  (:import [java.net URI]
           [java.net.http HttpClient HttpRequest HttpRequest$BodyPublishers
            HttpResponse$BodyHandlers]
           [java.nio.charset StandardCharsets]
           [java.time Duration]))

(def usage
  (str "Usage: clojure -M status.clj <command> [args]\n"
       "  health | status | peers | logs\n"
       "  add-peer <pubkey> <allowed-ips> [name]\n"
       "  remove-peer <pubkey>\n"
       "  sub <token> [plain|clash|singbox]\n"
       "  --help\n"
       "Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN"))

(def base
  (str/replace (or (not-empty (System/getenv "SVP_AGENT_URL"))
                   "http://127.0.0.1:8787")
               #"/+$" ""))
(def token (or (System/getenv "SVP_AGENT_TOKEN") ""))
(def client (-> (HttpClient/newBuilder)
                (.connectTimeout (Duration/ofSeconds 15))
                (.build)))

(defn- url-encode [^String s]
  (apply str
         (for [b (.getBytes s StandardCharsets/UTF_8)
               :let [c (bit-and b 0xff)]]
           (if (or (<= (int \A) c (int \Z)) (<= (int \a) c (int \z))
                   (<= (int \0) c (int \9))
                   (contains? #{\- \_ \. \~} (char c)))
             (char c)
             (format "%%%02X" c)))))

(defn- json-escape [^String s]
  (-> s
      (str/replace "\\" "\\\\")
      (str/replace "\"" "\\\"")
      (str/replace "\n" "\\n")
      (str/replace "\r" "\\r")
      (str/replace "\t" "\\t")))

(defn- request [method path auth payload]
  (if (and auth (empty? token))
    (do (binding [*out* *err*]
          (println "error: SVP_AGENT_TOKEN is not set (required for this command)"))
        2)
    (let [builder (-> (HttpRequest/newBuilder (URI/create (str base path)))
                      (.timeout (Duration/ofSeconds 15))
                      (.header "Accept" "application/json"))
          builder (if auth
                    (.header builder "Authorization" (str "Bearer " token))
                    builder)
          builder (if payload
                    (-> builder
                        (.header "Content-Type" "application/json")
                        (.method method (HttpRequest$BodyPublishers/ofString payload)))
                    (.method builder method (HttpRequest$BodyPublishers/noBody)))]
      (try
        (let [resp (.send client (.build builder)
                          (HttpResponse$BodyHandlers/ofString))
              code (.statusCode resp)
              shown (str/replace (.body resp) #"\n$" "")]
          (if (<= 200 code 299)
            (do (when (seq shown) (println shown)) 0)
            (do (binding [*out* *err*]
                  (println (str "error: " method " "
                                (first (str/split path #"\?"))
                                " -> HTTP " code))
                  (when (seq shown) (println shown)))
                1)))
        (catch Exception e
          (binding [*out* *err*]
            (println (str "error: cannot reach agent at " base ": "
                          (.getMessage e))))
          1)))))

(defn -main [& args]
  (let [[cmd & rest-args] args]
    (when (or (nil? cmd) (contains? #{"-h" "--help" "help"} cmd))
      (println usage)
      (System/exit (if (nil? cmd) 2 0)))
    (let [code
          (cond
            (and (= cmd "health") (empty? rest-args))
            (request "GET" "/api/health" false nil)

            (and (contains? #{"status" "peers" "logs"} cmd) (empty? rest-args))
            (request "GET" (str "/api/" cmd) true nil)

            (and (= cmd "add-peer") (<= 2 (count rest-args) 3))
            (let [[pubkey allowed name] rest-args
                  payload (str "{\"public_key\":\"" (json-escape pubkey)
                               "\",\"allowed_ips\":\"" (json-escape allowed) "\""
                               (when name
                                 (str ",\"name\":\"" (json-escape name) "\""))
                               "}")]
              (request "POST" "/api/peers" true payload))

            (and (= cmd "remove-peer") (= 1 (count rest-args)))
            (request "DELETE" (str "/api/peers/" (url-encode (first rest-args)))
                     true nil)

            (and (= cmd "sub") (<= 1 (count rest-args) 2))
            (let [fmt (or (second rest-args) "plain")]
              (if-not (contains? #{"plain" "clash" "singbox"} fmt)
                (do (binding [*out* *err*]
                      (println "error: format must be plain, clash or singbox"))
                    2)
                (request "GET"
                         (str "/sub/" (url-encode (first rest-args))
                              "?format=" fmt)
                         false nil)))

            :else -1)]
      (when (neg? code)
        (binding [*out* *err*] (println usage))
        (System/exit 2))
      (System/exit code))))

;; Script entry point (clojure -M status.clj <command> ...).
(apply -main *command-line-args*)
