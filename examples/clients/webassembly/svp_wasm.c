/* Secure VPN Panel - WebAssembly module, C edition.
 *
 * Function-for-function equivalent of status.wat, for toolchains
 * without wat2wasm: build.sh compiles this with clang --target=wasm32
 * when the WebAssembly Binary Toolkit is unavailable. The shipped
 * status.wasm is built from this file and verified in Node against
 * the same test vectors as the WAT source describes.
 *
 * Exports: memory, version, isValidPrefix, cidrHosts, cidrNetwork,
 * cidrBroadcast, cidrContains, parseIpv4, base64EncodedLength,
 * base64Encode. Memory layout: callers write input at >= 1024 and
 * output at >= 8192 (loader.js does exactly that).
 */
typedef unsigned char u8;
typedef unsigned int u32;
typedef long long i64;

static const char ALPHABET[] =
    "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

int version(void) { return 2; }

int isValidPrefix(int prefix) { return prefix >= 0 && prefix <= 32; }

static u32 mask_for(int prefix) {
    return prefix == 0 ? 0u : (0xFFFFFFFFu << (32 - prefix));
}

i64 cidrHosts(int prefix) {
    if (!isValidPrefix(prefix)) return -1;
    if (prefix == 32) return 1;
    if (prefix == 31) return 2; /* RFC 3021 point-to-point */
    return (i64)((1ULL << (32 - prefix)) - 2ULL);
}

u32 cidrNetwork(u32 ip, int prefix) {
    if (!isValidPrefix(prefix)) return 0;
    return ip & mask_for(prefix);
}

u32 cidrBroadcast(u32 ip, int prefix) {
    if (!isValidPrefix(prefix)) return 0;
    return (ip & mask_for(prefix)) | ~mask_for(prefix);
}

int cidrContains(u32 network, int prefix, u32 addr) {
    if (!isValidPrefix(prefix)) return -1;
    return (network & mask_for(prefix)) == (addr & mask_for(prefix));
}

i64 parseIpv4(const u8 *ptr, int len) {
    i64 result = 0;
    int octet = 0, digits = 0, parts = 0;
    for (int i = 0; i < len; i++) {
        u8 c = ptr[i];
        if (c == '.') {
            if (digits == 0 || octet > 255) return -1;
            result = (result << 8) | (i64)octet;
            parts++;
            octet = 0;
            digits = 0;
        } else if (c >= '0' && c <= '9') {
            octet = octet * 10 + (c - '0');
            digits++;
        } else {
            return -1;
        }
    }
    if (parts != 3 || digits == 0 || octet > 255) return -1;
    return (result << 8) | (i64)octet;
}

int base64EncodedLength(int len) {
    if (len < 0) return -1;
    return ((len + 2) / 3) * 4;
}

int base64Encode(const u8 *in, int len, u8 *out) {
    if (len < 0) return -1;
    int pos = 0;
    for (int i = 0; i < len; i += 3) {
        int b1 = in[i];
        int b2 = (i + 1 < len) ? in[i + 1] : 0;
        int b3 = (i + 2 < len) ? in[i + 2] : 0;
        out[pos++] = (u8)ALPHABET[b1 >> 2];
        out[pos++] = (u8)ALPHABET[((b1 & 3) << 4) | (b2 >> 4)];
        out[pos++] = (i + 1 < len)
            ? (u8)ALPHABET[((b2 & 15) << 2) | (b3 >> 6)] : (u8)'=';
        out[pos++] = (i + 2 < len) ? (u8)ALPHABET[b3 & 63] : (u8)'=';
    }
    return pos;
}
