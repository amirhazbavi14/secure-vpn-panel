// Secure VPN Panel — Objective-C API client example (health + status check).
// Foundation only. Uses NSURLConnection's synchronous API because it works on
// both macOS and GNUstep (NSURLSession support in GNUstep is incomplete);
// on macOS it is deprecated but functional. See README.md for build commands.
#import <Foundation/Foundation.h>
#include <stdlib.h>
#include <stdio.h>

static BOOL getURL(NSString *urlString, NSString *token) {
    NSURL *url = [NSURL URLWithString:urlString];
    if (url == nil) {
        fprintf(stderr, "invalid URL: %s\n", [urlString UTF8String]);
        return NO;
    }
    NSMutableURLRequest *req =
        [NSMutableURLRequest requestWithURL:url
                                cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                            timeoutInterval:15.0];
    if (token != nil) {
        [req setValue:[NSString stringWithFormat:@"Bearer %@", token]
            forHTTPHeaderField:@"Authorization"];
    }
    NSHTTPURLResponse *resp = nil;
    NSError *error = nil;
    NSData *data = [NSURLConnection sendSynchronousRequest:req
                                         returningResponse:&resp
                                                     error:&error];
    if (data == nil) {
        fprintf(stderr, "request failed for %s: %s\n", [urlString UTF8String],
                [[error localizedDescription] UTF8String]);
        return NO;
    }
    NSString *body = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    printf("%s -> HTTP %ld\n%s\n", [urlString UTF8String], (long)[resp statusCode],
           body ? [body UTF8String] : "(non-UTF-8 body)");
#if !__has_feature(objc_arc)
    [body release];
#endif
    return [resp statusCode] == 200;
}

int main(void) {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];

    const char *envUrl = getenv("SVP_AGENT_URL");
    NSString *base = envUrl ? [NSString stringWithUTF8String:envUrl]
                            : @"http://127.0.0.1:8787";
    while ([base hasSuffix:@"/"]) {
        base = [base substringToIndex:[base length] - 1];
    }
    const char *envToken = getenv("SVP_AGENT_TOKEN");
    NSString *token = envToken ? [NSString stringWithUTF8String:envToken] : @"";

    BOOL health = getURL([base stringByAppendingString:@"/api/health"], nil);
    BOOL status = getURL([base stringByAppendingString:@"/api/status"], token);

    [pool drain];
    return (health && status) ? 0 : 1;
}
