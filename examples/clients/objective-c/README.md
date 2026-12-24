# Objective-C client example

Calls `GET /api/health` (public) and `GET /api/status` (Bearer token) on the
agent API, prints both responses, and exits `1` if either fails or is not HTTP 200.
Foundation only. It uses `NSURLConnection`'s synchronous API (deprecated on
macOS but still functional) because GNUstep's `NSURLSession` support is
incomplete; the same source builds in both places.

## Prerequisites

- macOS: Xcode command-line tools (`xcode-select --install`), or
- Linux: GNUstep Base + clang (`gnustep-devel` / `libgnustep-base-dev` package,
  which provides `gnustep-config`)
- A running agent (see `examples/install-agent.sh` in the project root)

## Build and run

macOS:

```sh
clang -fobjc-arc -framework Foundation status.m -o status
```

Linux with GNUstep:

```sh
clang status.m $(gnustep-config --objc-flags) $(gnustep-config --base-libs) -o status
# If linking/runtime errors mention the Objective-C runtime, add:
#   -fobjc-runtime=gnustep-2.0   (matching how your GNUstep was built)
```

Then:

```sh
export SVP_AGENT_URL="http://127.0.0.1:8787"   # default if unset
export SVP_AGENT_TOKEN="your-agent-token"
./status
echo "exit code: $?"
```

Use an `https://` URL when the agent is behind a TLS reverse proxy, so the
token is not sent in clear text.
