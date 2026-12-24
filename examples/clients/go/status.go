// Secure VPN Panel — Go API client example (health + status check).
// Standard library only. Adapted from ../status.go (added the health call).
//
// Usage:
//
//	SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=... go run status.go
//
// SVP_AGENT_URL defaults to http://127.0.0.1:8787. HTTPS URLs work too
// (put the agent behind an HTTPS reverse proxy for remote use).
// Exit code: 0 if both calls return HTTP 200, 1 otherwise.
package main

import (
	"fmt"
	"io"
	"net/http"
	"os"
	"strings"
	"time"
)

// get performs one GET and prints "<label>: <status> <body>".
// It reports whether the response was HTTP 200.
func get(client *http.Client, label, url, token string) bool {
	req, err := http.NewRequest("GET", url, nil)
	if err != nil {
		fmt.Fprintf(os.Stderr, "%s: bad URL: %v\n", label, err)
		return false
	}
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	resp, err := client.Do(req)
	if err != nil {
		fmt.Fprintf(os.Stderr, "%s: unreachable: %v\n", label, err)
		return false
	}
	defer resp.Body.Close()
	body, err := io.ReadAll(resp.Body)
	if err != nil {
		fmt.Fprintf(os.Stderr, "%s: reading body: %v\n", label, err)
		return false
	}
	fmt.Printf("%s: %s %s\n", label, resp.Status, strings.TrimSpace(string(body)))
	return resp.StatusCode == http.StatusOK
}

func main() {
	base := os.Getenv("SVP_AGENT_URL")
	if base == "" {
		base = "http://127.0.0.1:8787"
	}
	base = strings.TrimRight(base, "/")
	token := os.Getenv("SVP_AGENT_TOKEN")

	client := &http.Client{Timeout: 15 * time.Second}
	ok := get(client, "health", base+"/api/health", "") // public, no token
	ok = get(client, "status", base+"/api/status", token) && ok
	if !ok {
		os.Exit(1)
	}
}
