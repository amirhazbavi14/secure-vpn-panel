// Secure VPN Panel - complete Objective-C client for the agent API.
// Foundation only. Uses NSURLConnection's synchronous API because it
// works on both macOS and GNUstep (NSURLSession support in GNUstep is
// incomplete); on macOS it is deprecated but functional.
// Subcommands: health, status, peers, logs,
// add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
// sub <token> [plain|clash|singbox], --help.
// Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
// (Bearer for /api/* except public health; never printed).
// Build (macOS):  clang -framework Foundation status.m -o status
// Build (GNUstep): clang $(gnustep-config --objc-flags) status.m \
//                    -o status $(gnustep-config --base-libs)
// Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
#import <Foundation/Foundation.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>

static NSString *baseURL;
static NSString *agentToken;

static const char *USAGE =
    "Usage: status <command> [args]\n"
    "  health | status | peers | logs\n"
    "  add-peer <pubkey> <allowed-ips> [name]\n"
    "  remove-peer <pubkey>\n"
    "  sub <token> [plain|clash|singbox]\n"
    "  --help\n"
    "Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN\n";

static NSString *urlEncode(NSString *s) {
    NSMutableCharacterSet *allowed =
        [[NSCharacterSet alphanumericCharacterSet] mutableCopy];
    [allowed addCharactersInString:@"-_.~"];
    return [s stringByAddingPercentEncodingWithAllowedCharacters:allowed];
}

static int request(NSString *method, NSString *path, BOOL auth,
                   NSDictionary *payload) {
    if (auth && [agentToken length] == 0) {
        fprintf(stderr,
                "error: SVP_AGENT_TOKEN is not set (required for this command)\n");
        return 2;
    }
    NSString *urlString = [baseURL stringByAppendingString:path];
    NSURL *url = [NSURL URLWithString:urlString];
    if (url == nil) {
        fprintf(stderr, "error: invalid URL %s\n", [urlString UTF8String]);
        return 1;
    }
    NSMutableURLRequest *req =
        [NSMutableURLRequest requestWithURL:url
                                cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                            timeoutInterval:15.0];
    [req setHTTPMethod:method];
    [req setValue:@"application/json" forHTTPHeaderField:@"Accept"];
    if (auth) {
        [req setValue:[NSString stringWithFormat:@"Bearer %@", agentToken]
            forHTTPHeaderField:@"Authorization"];
    }
    if (payload != nil) {
        [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
        [req setHTTPBody:[NSJSONSerialization dataWithJSONObject:payload
                                                          options:0
                                                            error:NULL]];
    }
    NSHTTPURLResponse *resp = nil;
    NSError *error = nil;
    NSData *data = [NSURLConnection sendSynchronousRequest:req
                                         returningResponse:&resp
                                                     error:&error];
    if (data == nil) {
        fprintf(stderr, "error: cannot reach agent at %s: %s\n",
                [baseURL UTF8String],
                error ? [[error localizedDescription] UTF8String] : "unknown");
        return 1;
    }
    NSString *body = [[NSString alloc] initWithData:data
                                           encoding:NSUTF8StringEncoding];
    NSString *shown = body ? body : @"(non-UTF-8 body)";
    if ([shown hasSuffix:@"\n"]) {
        shown = [shown substringToIndex:[shown length] - 1];
    }
    long code = (long)[resp statusCode];
    int rc;
    if (code >= 200 && code < 300) {
        if ([shown length] > 0) printf("%s\n", [shown UTF8String]);
        rc = 0;
    } else {
        NSString *clean = [[path componentsSeparatedByString:@"?"] firstObject];
        fprintf(stderr, "error: %s %s -> HTTP %ld\n",
                [method UTF8String], [clean UTF8String], code);
        if ([shown length] > 0) fprintf(stderr, "%s\n", [shown UTF8String]);
        rc = 1;
    }
#if !__has_feature(objc_arc)
    [body release];
#endif
    return rc;
}

int main(int argc, const char *argv[]) {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    int rc;
    if (argc < 2 || strcmp(argv[1], "-h") == 0 ||
        strcmp(argv[1], "--help") == 0 || strcmp(argv[1], "help") == 0) {
        fputs(USAGE, argc < 2 ? stderr : stdout);
        [pool drain];
        return argc < 2 ? 2 : 0;
    }
    const char *envUrl = getenv("SVP_AGENT_URL");
    baseURL = (envUrl && envUrl[0]) ? [NSString stringWithUTF8String:envUrl]
                                    : @"http://127.0.0.1:8787";
    while ([baseURL hasSuffix:@"/"]) {
        baseURL = [baseURL substringToIndex:[baseURL length] - 1];
    }
    const char *envToken = getenv("SVP_AGENT_TOKEN");
    agentToken = envToken ? [NSString stringWithUTF8String:envToken] : @"";

    NSString *cmd = [NSString stringWithUTF8String:argv[1]];
    rc = -1;
    if ([cmd isEqualToString:@"health"] && argc == 2) {
        rc = request(@"GET", @"/api/health", NO, nil);
    } else if (([cmd isEqualToString:@"status"] ||
                [cmd isEqualToString:@"peers"] ||
                [cmd isEqualToString:@"logs"]) && argc == 2) {
        rc = request(@"GET", [NSString stringWithFormat:@"/api/%@", cmd],
                     YES, nil);
    } else if ([cmd isEqualToString:@"add-peer"] && (argc == 4 || argc == 5)) {
        NSMutableDictionary *payload = [NSMutableDictionary dictionary];
        [payload setObject:[NSString stringWithUTF8String:argv[2]]
                    forKey:@"public_key"];
        [payload setObject:[NSString stringWithUTF8String:argv[3]]
                    forKey:@"allowed_ips"];
        if (argc == 5) {
            [payload setObject:[NSString stringWithUTF8String:argv[4]]
                        forKey:@"name"];
        }
        rc = request(@"POST", @"/api/peers", YES, payload);
    } else if ([cmd isEqualToString:@"remove-peer"] && argc == 3) {
        NSString *path = [NSString stringWithFormat:@"/api/peers/%@",
            urlEncode([NSString stringWithUTF8String:argv[2]])];
        rc = request(@"DELETE", path, YES, nil);
    } else if ([cmd isEqualToString:@"sub"] && (argc == 3 || argc == 4)) {
        NSString *fmt = argc == 4 ? [NSString stringWithUTF8String:argv[3]]
                                  : @"plain";
        if (![fmt isEqualToString:@"plain"] &&
            ![fmt isEqualToString:@"clash"] &&
            ![fmt isEqualToString:@"singbox"]) {
            fprintf(stderr, "error: format must be plain, clash or singbox\n");
            [pool drain];
            return 2;
        }
        NSString *path = [NSString stringWithFormat:@"/sub/%@?format=%@",
            urlEncode([NSString stringWithUTF8String:argv[2]]), fmt];
        rc = request(@"GET", path, NO, nil);
    }
    if (rc < 0) {
        fputs(USAGE, stderr);
        rc = 2;
    }
    [pool drain];
    return rc;
}
