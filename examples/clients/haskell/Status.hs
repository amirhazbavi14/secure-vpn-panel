{-
Secure VPN Panel — Haskell API client example (health + status check).

Honest prerequisite: Haskell's standard library (base) has no HTTP client,
and the usual libraries (http-client, Network.HTTP) are Hackage packages,
not stdlib. So this example uses only GHC boot libraries (base + process)
and shells out to the `curl` command-line tool, which must be installed
and on PATH. The token is fed to curl via its stdin config (-K -), not as
a command-line argument, so it does not show up in the process list.
HTTPS URLs work because curl handles TLS.

Usage:
  SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=... runghc Status.hs
  -- or compile: ghc -O Status.hs -o status && ./status

SVP_AGENT_URL defaults to http://127.0.0.1:8787.
Exit code: 0 if both calls return HTTP 200, 1 otherwise.
-}
module Main (main) where

import Data.Char (isSpace)
import Data.List (dropWhileEnd)
import System.Environment (lookupEnv)
import System.Exit (ExitCode (..), exitFailure)
import System.IO (hPutStr, hPutStrLn, stderr)
import System.Process
  ( CreateProcess (std_in, std_out, std_err)
  , StdStream (CreatePipe, Inherit)
  , createProcess
  , proc
  , waitForProcess
  )
import Control.Exception (IOException, try)
import System.IO (hClose, hGetContents)

trim :: String -> String
trim = dropWhileEnd isSpace . dropWhile isSpace

-- Escape a value for a double-quoted curl config string.
escapeConfig :: String -> String
escapeConfig = concatMap esc
  where
    esc '"' = "\\\""
    esc '\\' = "\\\\"
    esc c = [c]

-- One GET via curl; prints "<label>: <code> <body>".
-- Returns True on HTTP 200. curl appends "\n<http_code>" via -w, which we
-- split back off the body.
check :: String -> String -> Maybe String -> IO Bool
check label url mToken = do
  let config = unlines $
        [ "url = \"" ++ escapeConfig url ++ "\""
        , "silent"
        , "show-error"
        , "max-time = 15"
        , "write-out = \"\\n%{http_code}\""
        ] ++ case mToken of
               Just t | not (null t) ->
                 ["header = \"Authorization: Bearer " ++ escapeConfig t ++ "\""]
               _ -> []
      cp = (proc "curl" ["-K", "-"])
             { std_in = CreatePipe, std_out = CreatePipe, std_err = Inherit }
  result <- try $ do
    (Just hin, Just hout, _, ph) <- createProcess cp
    hPutStr hin config
    hClose hin
    out <- hGetContents hout
    -- Force the full output before waiting, so curl cannot block on a
    -- full pipe.
    let n = length out
    code <- n `seq` waitForProcess ph
    pure (code, out)
  case result of
    Left e -> do
      hPutStrLn stderr (label ++ ": cannot run curl (is it installed?): "
                        ++ show (e :: IOException))
      pure False
    Right (exitCode, out) ->
      case break (== '\n') (reverse (trim out)) of
        (revCode, '\n' : revBody)
          | [(httpCode, "")] <- reads (reverse revCode) :: [(Int, String)] -> do
              putStrLn (label ++ ": " ++ show httpCode ++ " "
                        ++ trim (reverse revBody))
              pure (httpCode == 200 && exitCode == ExitSuccess)
        _ -> do
          hPutStrLn stderr (label ++ ": unexpected curl output: " ++ trim out)
          pure False

main :: IO ()
main = do
  mBase <- lookupEnv "SVP_AGENT_URL"
  token <- lookupEnv "SVP_AGENT_TOKEN"
  let base = dropWhileEnd (== '/') (maybe "http://127.0.0.1:8787" id mBase)
  okHealth <- check "health" (base ++ "/api/health") Nothing -- public
  okStatus <- check "status" (base ++ "/api/status") token
  if okHealth && okStatus then pure () else exitFailure
