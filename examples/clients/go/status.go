// Secure VPN Panel - complete Go client for the agent API.
// Standard library only. Subcommands: health, status, peers, logs,
// add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
// sub <token> [plain|clash|singbox], --help.
// Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
// (Bearer for /api/* except public health; never printed).
// Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"os"
	"strings"
	"time"
)

const usage = `Usage: status <command> [args]
  health | status | peers | logs
  add-peer <pubkey> <allowed-ips> [name]
  remove-peer <pubkey>
  sub <token> [plain|clash|singbox]
  --help
Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN`

var (
	base  string
	token string
)

func request(method, path string, auth bool, payload map[string]string) int {
	if auth && token == "" {
		fmt.Fprintln(os.Stderr, "error: SVP_AGENT_TOKEN is not set (required for this command)")
		return 2
	}
	var body io.Reader
	if payload != nil {
		raw, _ := json.Marshal(payload)
		body = bytes.NewReader(raw)
	}
	req, err := http.NewRequest(method, base+path, body)
	if err != nil {
		fmt.Fprintf(os.Stderr, "error: bad URL: %v\n", err)
		return 1
	}
	req.Header.Set("Accept", "application/json")
	if auth {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	if payload != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	client := &http.Client{Timeout: 15 * time.Second}
	resp, err := client.Do(req)
	if err != nil {
		fmt.Fprintf(os.Stderr, "error: cannot reach agent at %s: %v\n", base, err)
		return 1
	}
	defer resp.Body.Close()
	raw, err := io.ReadAll(resp.Body)
	if err != nil {
		fmt.Fprintf(os.Stderr, "error: reading response: %v\n", err)
		return 1
	}
	shown := strings.TrimRight(string(raw), "\n")
	var decoded any
	if json.Unmarshal(raw, &decoded) == nil {
		if pretty, err := json.MarshalIndent(decoded, "", "  "); err == nil {
			shown = string(pretty)
		}
	}
	if resp.StatusCode >= 200 && resp.StatusCode < 300 {
		if shown != "" {
			fmt.Println(shown)
		}
		return 0
	}
	clean := strings.SplitN(path, "?", 2)[0]
	fmt.Fprintf(os.Stderr, "error: %s %s -> HTTP %d\n", method, clean, resp.StatusCode)
	if shown != "" {
		fmt.Fprintln(os.Stderr, shown)
	}
	return 1
}

func main() {
	base = os.Getenv("SVP_AGENT_URL")
	if base == "" {
		base = "http://127.0.0.1:8787"
	}
	base = strings.TrimRight(base, "/")
	token = os.Getenv("SVP_AGENT_TOKEN")

	args := os.Args[1:]
	if len(args) == 0 || args[0] == "-h" || args[0] == "--help" || args[0] == "help" {
		fmt.Println(usage)
		if len(args) == 0 {
			os.Exit(2)
		}
		return
	}
	cmd, rest := args[0], args[1:]
	code := -1
	switch {
	case cmd == "health" && len(rest) == 0:
		code = request("GET", "/api/health", false, nil)
	case (cmd == "status" || cmd == "peers" || cmd == "logs") && len(rest) == 0:
		code = request("GET", "/api/"+cmd, true, nil)
	case cmd == "add-peer" && (len(rest) == 2 || len(rest) == 3):
		payload := map[string]string{"public_key": rest[0], "allowed_ips": rest[1]}
		if len(rest) == 3 {
			payload["name"] = rest[2]
		}
		code = request("POST", "/api/peers", true, payload)
	case cmd == "remove-peer" && len(rest) == 1:
		code = request("DELETE", "/api/peers/"+url.PathEscape(rest[0]), true, nil)
	case cmd == "sub" && (len(rest) == 1 || len(rest) == 2):
		format := "plain"
		if len(rest) == 2 {
			format = rest[1]
		}
		if format != "plain" && format != "clash" && format != "singbox" {
			fmt.Fprintln(os.Stderr, "error: format must be plain, clash or singbox")
			os.Exit(2)
		}
		code = request("GET", "/sub/"+url.PathEscape(rest[0])+"?format="+format, false, nil)
	}
	if code < 0 {
		fmt.Fprintln(os.Stderr, usage)
		os.Exit(2)
	}
	os.Exit(code)
}
