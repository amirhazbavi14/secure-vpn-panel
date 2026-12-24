// Secure VPN Panel - complete Zig client for the agent API.
// Standard library only (std.http.Client). Targets Zig 0.13.x / 0.14.x
// (the std.http.Client.fetch and ArrayList APIs changed in 0.15).
// Subcommands: health, status, peers, logs,
// add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
// sub <token> [plain|clash|singbox], --help.
// Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
// (Bearer for /api/* except public health; never printed).
// Build & run: zig build-exe status.zig -O ReleaseSafe && ./status health
// Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
const std = @import("std");

const usage =
    \\Usage: status <command> [args]
    \\  health | status | peers | logs
    \\  add-peer <pubkey> <allowed-ips> [name]
    \\  remove-peer <pubkey>
    \\  sub <token> [plain|clash|singbox]
    \\  --help
    \\Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
;

var base: []const u8 = "http://127.0.0.1:8787";
var token: []const u8 = "";

fn urlEncode(allocator: std.mem.Allocator, s: []const u8) ![]u8 {
    var out = std.ArrayList(u8).init(allocator);
    errdefer out.deinit();
    for (s) |c| {
        if (std.ascii.isAlphanumeric(c) or c == '-' or c == '_' or
            c == '.' or c == '~')
        {
            try out.append(c);
        } else {
            try out.writer().print("%{X:0>2}", .{c});
        }
    }
    return out.toOwnedSlice();
}

fn jsonEscape(allocator: std.mem.Allocator, s: []const u8) ![]u8 {
    var out = std.ArrayList(u8).init(allocator);
    errdefer out.deinit();
    for (s) |c| {
        switch (c) {
            '"' => try out.appendSlice("\\\""),
            '\\' => try out.appendSlice("\\\\"),
            '\n' => try out.appendSlice("\\n"),
            '\r' => try out.appendSlice("\\r"),
            '\t' => try out.appendSlice("\\t"),
            else => if (c < 0x20) {
                try out.writer().print("\\u{x:0>4}", .{c});
            } else {
                try out.append(c);
            },
        }
    }
    return out.toOwnedSlice();
}

fn request(
    allocator: std.mem.Allocator,
    client: *std.http.Client,
    method: std.http.Method,
    path: []const u8,
    auth: bool,
    payload: ?[]const u8,
) !u8 {
    if (auth and token.len == 0) {
        std.debug.print(
            "error: SVP_AGENT_TOKEN is not set (required for this command)\n",
            .{},
        );
        return 2;
    }
    var headers = std.ArrayList(std.http.Header).init(allocator);
    defer headers.deinit();
    try headers.append(.{ .name = "Accept", .value = "application/json" });
    var auth_value: ?[]u8 = null;
    defer if (auth_value) |v| allocator.free(v);
    if (auth) {
        auth_value = try std.fmt.allocPrint(allocator, "Bearer {s}", .{token});
        try headers.append(.{ .name = "Authorization", .value = auth_value.? });
    }
    if (payload != null) {
        try headers.append(.{
            .name = "Content-Type",
            .value = "application/json",
        });
    }
    const url = try std.fmt.allocPrint(allocator, "{s}{s}", .{ base, path });
    defer allocator.free(url);
    var body = std.ArrayList(u8).init(allocator);
    defer body.deinit();
    const result = client.fetch(.{
        .location = .{ .url = url },
        .method = method,
        .payload = payload,
        .extra_headers = headers.items,
        .response_storage = .{ .dynamic = &body },
        .max_append_size = 4 * 1024 * 1024,
    }) catch |err| {
        std.debug.print("error: cannot reach agent at {s}: {s}\n", .{
            base, @errorName(err),
        });
        return 1;
    };
    const shown = std.mem.trimRight(u8, body.items, "\n");
    const code = @intFromEnum(result.status);
    const stdout = std.io.getStdOut().writer();
    if (code >= 200 and code < 300) {
        if (shown.len > 0) try stdout.print("{s}\n", .{shown});
        return 0;
    }
    const clean = if (std.mem.indexOfScalar(u8, path, '?')) |i|
        path[0..i]
    else
        path;
    std.debug.print("error: {s} {s} -> HTTP {d}\n", .{
        @tagName(method), clean, code,
    });
    if (shown.len > 0) std.debug.print("{s}\n", .{shown});
    return 1;
}

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);
    const stdout = std.io.getStdOut().writer();
    if (args.len < 2 or std.mem.eql(u8, args[1], "-h") or
        std.mem.eql(u8, args[1], "--help") or
        std.mem.eql(u8, args[1], "help"))
    {
        try stdout.print("{s}\n", .{usage});
        std.process.exit(if (args.len < 2) 2 else 0);
    }

    const base_owned = std.process.getEnvVarOwned(allocator, "SVP_AGENT_URL") catch
        try allocator.dupe(u8, "http://127.0.0.1:8787");
    defer allocator.free(base_owned);
    base = std.mem.trimRight(u8, base_owned, "/");
    if (base.len == 0) base = "http://127.0.0.1:8787";
    const token_owned = std.process.getEnvVarOwned(allocator, "SVP_AGENT_TOKEN") catch
        try allocator.dupe(u8, "");
    defer allocator.free(token_owned);
    token = token_owned;

    var client = std.http.Client{ .allocator = allocator };
    defer client.deinit();

    const cmd = args[1];
    const rest = args[2..];
    var code: ?u8 = null;
    if (std.mem.eql(u8, cmd, "health") and rest.len == 0) {
        code = try request(allocator, &client, .GET, "/api/health", false, null);
    } else if ((std.mem.eql(u8, cmd, "status") or
        std.mem.eql(u8, cmd, "peers") or
        std.mem.eql(u8, cmd, "logs")) and rest.len == 0)
    {
        const path = try std.fmt.allocPrint(allocator, "/api/{s}", .{cmd});
        defer allocator.free(path);
        code = try request(allocator, &client, .GET, path, true, null);
    } else if (std.mem.eql(u8, cmd, "add-peer") and
        (rest.len == 2 or rest.len == 3))
    {
        const e1 = try jsonEscape(allocator, rest[0]);
        defer allocator.free(e1);
        const e2 = try jsonEscape(allocator, rest[1]);
        defer allocator.free(e2);
        const payload = if (rest.len == 3) blk: {
            const e3 = try jsonEscape(allocator, rest[2]);
            defer allocator.free(e3);
            break :blk try std.fmt.allocPrint(
                allocator,
                "{{\"public_key\":\"{s}\",\"allowed_ips\":\"{s}\",\"name\":\"{s}\"}}",
                .{ e1, e2, e3 },
            );
        } else try std.fmt.allocPrint(
            allocator,
            "{{\"public_key\":\"{s}\",\"allowed_ips\":\"{s}\"}}",
            .{ e1, e2 },
        );
        defer allocator.free(payload);
        code = try request(allocator, &client, .POST, "/api/peers", true, payload);
    } else if (std.mem.eql(u8, cmd, "remove-peer") and rest.len == 1) {
        const enc = try urlEncode(allocator, rest[0]);
        defer allocator.free(enc);
        const path = try std.fmt.allocPrint(allocator, "/api/peers/{s}", .{enc});
        defer allocator.free(path);
        code = try request(allocator, &client, .DELETE, path, true, null);
    } else if (std.mem.eql(u8, cmd, "sub") and
        (rest.len == 1 or rest.len == 2))
    {
        const fmt = if (rest.len == 2) rest[1] else "plain";
        if (!std.mem.eql(u8, fmt, "plain") and
            !std.mem.eql(u8, fmt, "clash") and
            !std.mem.eql(u8, fmt, "singbox"))
        {
            std.debug.print("error: format must be plain, clash or singbox\n", .{});
            std.process.exit(2);
        }
        const enc = try urlEncode(allocator, rest[0]);
        defer allocator.free(enc);
        const path = try std.fmt.allocPrint(
            allocator,
            "/sub/{s}?format={s}",
            .{ enc, fmt },
        );
        defer allocator.free(path);
        code = try request(allocator, &client, .GET, path, false, null);
    }
    if (code == null) {
        std.debug.print("{s}\n", .{usage});
        std.process.exit(2);
    }
    std.process.exit(code.?);
}
