{-
Secure VPN Panel - complete Haskell client for the agent API.

Honest prerequisite: Haskell's standard library (base) has no HTTP
client, and the usual libraries (http-client, Network.HTTP) are
Hackage packages, not stdlib. So this client uses only GHC boot
libraries (base + process) and shells out to the `curl` command-line
tool, which must be installed and on PATH. The token and any request
body are fed to curl via its stdin config (-K -), not as command-line
arguments, so they do not show up in the process list. HTTPS works
because curl handles TLS.

Subcommands: health, status, peers, logs,
add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
sub <token> [plain|clash|singbox], --help.
Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
(Bearer for /api/* except public health; never printed).
Run: runghc Status.hs health
  or ghc -O Status.hs -o status && ./status health
Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
-}
module Main (main) where

import Control.Exception (IOException, try)
import Data.Char (isSpace)
import Data.List (dropWhileEnd)
import System.Environment (getArgs, lookupEnv)
import System.Exit (ExitCode (..), exitWith)
import System.IO (hClose, hGetContents, hPutStr, hPutStrLn, stderr)
import System.Process
  ( CreateProcess (std_err, std_in, std_out)
  , StdStream (CreatePipe, Inherit)
  , createProcess
  , proc
  , waitForProcess
  )

usage :: String
usage = unlines
  [ "Usage: Status <command> [args]"
  , "  health | status | peers | logs"
  , "  add-peer <pubkey> <allowed-ips> [name]"
  , "  remove-peer <pubkey>"
  , "  sub <token> [plain|clash|singbox]"
  , "  --help"
  , "Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN"
  ]

trim :: String -> String
trim = dropWhileEnd isSpace . dropWhile isSpace

-- Escape a value for a double-quoted curl config string.
escapeConfig :: String -> String
escapeConfig = concatMap esc
  where
    esc '"' = "\\\""
    esc '\\' = "\\\\"
    esc '\n' = "\\n"
    esc '\r' = "\\r"
    esc '\t' = "\\t"
    esc c = [c]

urlEncode :: String -> String
urlEncode = concatMap enc
  where
    enc c
      | c `elem` unreserved = [c]
      | otherwise = '%' : hex (fromEnum c)
    unreserved = ['A' .. 'Z'] ++ ['a' .. 'z'] ++ ['0' .. '9'] ++ "-_.~"
    hex n = [digits !! (n `div` 16), digits !! (n `mod` 16)]
    digits = "0123456789ABCDEF"

jsonEscape :: String -> String
jsonEscape = concatMap esc
  where
    esc '"' = "\\\""
    esc '\\' = "\\\\"
    esc '\n' = "\\n"
    esc '\r' = "\\r"
    esc '\t' = "\\t"
    esc c = [c]

-- One request via curl. Auth = Just token (required, may be empty ->
-- usage error), Nothing = public route. Returns the exit code.
request :: String -> String -> String -> Maybe String -> Maybe String -> IO Int
request base method path mToken mPayload
  | Just "" <- mToken = do
      hPutStrLn stderr
        "error: SVP_AGENT_TOKEN is not set (required for this command)"
      pure 2
  | otherwise = do
      let config = unlines $
            [ "url = \"" ++ escapeConfig (base ++ path) ++ "\""
            , "request = \"" ++ method ++ "\""
            , "silent"
            , "show-error"
            , "max-time = 15"
            , "header = \"Accept: application/json\""
            , "write-out = \"\\n%{http_code}\""
            ]
            ++ case mToken of
                 Just t ->
                   ["header = \"Authorization: Bearer " ++ escapeConfig t ++ "\""]
                 Nothing -> []
            ++ case mPayload of
                 Just p ->
                   [ "header = \"Content-Type: application/json\""
                   , "data = \"" ++ escapeConfig p ++ "\""
                   ]
                 Nothing -> []
          cp = (proc "curl" ["-K", "-"])
                 { std_in = CreatePipe, std_out = CreatePipe, std_err = Inherit }
      result <- try $ do
        (Just hin, Just hout, _, ph) <- createProcess cp
        hPutStr hin config
        hClose hin
        out <- hGetContents hout
        let n = length out
        code <- n `seq` waitForProcess ph
        pure (code, out)
      case result of
        Left e -> do
          hPutStrLn stderr ("error: cannot run curl (is it installed?): "
                            ++ show (e :: IOException))
          pure 1
        Right (exitCode, out) ->
          case break (== '\n') (reverse (trim out)) of
            (revCode, '\n' : revBody)
              | [(httpCode, "")] <- reads (reverse revCode) :: [(Int, String)] -> do
                  let shown = trim (reverse revBody)
                  if httpCode >= 200 && httpCode < 300
                     && exitCode == ExitSuccess
                    then do
                      if null shown then pure () else putStrLn shown
                      pure 0
                    else do
                      hPutStrLn stderr
                        ("error: " ++ method ++ " " ++ takeWhile (/= '?') path
                         ++ " -> HTTP " ++ show httpCode)
                      if null shown then pure () else hPutStrLn stderr shown
                      pure 1
            _ -> do
              hPutStrLn stderr ("error: cannot reach agent at " ++ base)
              pure 1

main :: IO ()
main = do
  args <- getArgs
  mBase <- lookupEnv "SVP_AGENT_URL"
  mToken <- lookupEnv "SVP_AGENT_TOKEN"
  let base = dropWhileEnd (== '/')
               (maybe "http://127.0.0.1:8787" id mBase)
      token = maybe "" id mToken
      auth = Just token
  code <- case args of
    [] -> putStr usage >> pure 2
    [flag] | flag `elem` ["-h", "--help", "help"] -> putStr usage >> pure 0
    ["health"] -> request base "GET" "/api/health" Nothing Nothing
    [cmd] | cmd `elem` ["status", "peers", "logs"] ->
      request base "GET" ("/api/" ++ cmd) auth Nothing
    ["add-peer", pubkey, allowed] ->
      request base "POST" "/api/peers" auth
        (Just ("{\"public_key\":\"" ++ jsonEscape pubkey
               ++ "\",\"allowed_ips\":\"" ++ jsonEscape allowed ++ "\"}"))
    ["add-peer", pubkey, allowed, name] ->
      request base "POST" "/api/peers" auth
        (Just ("{\"public_key\":\"" ++ jsonEscape pubkey
               ++ "\",\"allowed_ips\":\"" ++ jsonEscape allowed
               ++ "\",\"name\":\"" ++ jsonEscape name ++ "\"}"))
    ["remove-peer", pubkey] ->
      request base "DELETE" ("/api/peers/" ++ urlEncode pubkey) auth Nothing
    ["sub", subToken] ->
      request base "GET" ("/sub/" ++ urlEncode subToken ++ "?format=plain")
        Nothing Nothing
    ["sub", subToken, fmt]
      | fmt `elem` ["plain", "clash", "singbox"] ->
          request base "GET"
            ("/sub/" ++ urlEncode subToken ++ "?format=" ++ fmt)
            Nothing Nothing
      | otherwise -> do
          hPutStrLn stderr "error: format must be plain, clash or singbox"
          pure 2
    _ -> hPutStr stderr usage >> pure 2
  exitWith (if code == 0 then ExitSuccess else ExitFailure code)
