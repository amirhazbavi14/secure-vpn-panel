// Secure VPN Panel - Zig API client example (status check).
// Uses std.http.Client from the standard library. Targets Zig 0.13.x /
// 0.14.x (the std.http.Client.fetch API changed in later releases).
// Usage:
//   SVP_AGENT_URL=https://vpn.example.com SVP_AGENT_TOKEN=<token> ./status

const std = @import("std");

const Result = struct {
    status: std.http.Status,
    body: []u8,
};

fn get(
    allocator: std.mem.Allocator,
    client: *std.http.Client,
    url: []const u8,
    token: ?[]const u8,
) !Result {
    var headers = std.ArrayList(std.http.Header).init(allocator);
    defer headers.deinit();
    var auth_value: ?[]u8 = null;
    defer if (auth_value) |v| allocator.free(v);
    if (token) |t| {
        auth_value = try std.fmt.allocPrint(allocator, "Bearer {s}", .{t});
        try headers.append(.{ .name = "Authorization", .value = auth_value.? });
    }

    var body = std.ArrayList(u8).init(allocator);
    errdefer body.deinit();
    const result = try client.fetch(.{
        .location = .{ .url = url },
        .extra_headers = headers.items,
        .response_storage = .{ .dynamic = &body },
        .max_append_size = 1024 * 1024,
    });
    return .{ .status = result.status, .body = try body.toOwnedSlice() };
}

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();
    const stdout = std.io.getStdOut().writer();

    const base_owned = std.process.getEnvVarOwned(allocator, "SVP_AGENT_URL") catch
        try allocator.dupe(u8, "http://127.0.0.1:8787");
    defer allocator.free(base_owned);
    const base = std.mem.trimRight(u8, base_owned, "/");
    const token = std.process.getEnvVarOwned(allocator, "SVP_AGENT_TOKEN") catch
        try allocator.dupe(u8, "");
    defer allocator.free(token);

    var client = std.http.Client{ .allocator = allocator };
    defer client.deinit();

    // Liveness check (public endpoint, no auth).
    const health_url = try std.fmt.allocPrint(allocator, "{s}/api/health", .{base});
    defer allocator.free(health_url);
    const health = get(allocator, &client, health_url, null) catch |err| {
        std.debug.print("unreachable: {s}\n", .{@errorName(err)});
        std.process.exit(1);
    };
    defer allocator.free(health.body);
    try stdout.print("health HTTP {d}: {s}\n", .{ @intFromEnum(health.status), health.body });

    if (token.len == 0) {
        std.debug.print("SVP_AGENT_TOKEN is not set; skipping /api/status.\n", .{});
        std.process.exit(2);
    }

    const status_url = try std.fmt.allocPrint(allocator, "{s}/api/status", .{base});
    defer allocator.free(status_url);
    const status = get(allocator, &client, status_url, token) catch |err| {
        std.debug.print("unreachable: {s}\n", .{@errorName(err)});
        std.process.exit(1);
    };
    defer allocator.free(status.body);
    try stdout.print("status HTTP {d}: {s}\n", .{ @intFromEnum(status.status), status.body });
    std.process.exit(if (status.status == .ok) 0 else 1);
}
