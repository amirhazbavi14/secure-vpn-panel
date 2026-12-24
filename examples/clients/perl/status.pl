#!/usr/bin/env perl
# Secure VPN Panel — Perl API client example (health + status check).
# Core modules only: the HTTP request is written by hand over
# IO::Socket::INET, so there is nothing to install from CPAN.
#
# Plain HTTP only — core Perl has no TLS client. That is fine for the
# default local agent (http://127.0.0.1:8787); for a remote agent behind
# an HTTPS proxy, install LWP::UserAgent + LWP::Protocol::https instead.
#
# Usage:
#   SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=... perl status.pl
#
# SVP_AGENT_URL defaults to http://127.0.0.1:8787.
# Exit code: 0 if both calls return HTTP 200, 1 otherwise.
use strict;
use warnings;
use IO::Socket::INET;

# Parse http://host[:port][/prefix] -> (host, port, prefix) or die.
sub parse_base {
    my ($url) = @_;
    $url =~ s{/+\z}{};
    $url =~ m{\Ahttp://(\[[^\]]+\]|[^/:]+)(?::([0-9]+))?(/.*)?\z}
        or die "only http://host[:port][/prefix] URLs are supported "
             . "(core Perl has no TLS): $url\n";
    my ($host, $port, $prefix) = ($1, $2 // 80, $3 // '');
    $host =~ s/\A\[(.*)\]\z/$1/;    # strip IPv6 brackets for the socket
    return ($host, $port, $prefix);
}

# Decode a chunked transfer-encoded body (proxies may use it; the agent
# itself sends Content-Length).
sub dechunk {
    my ($body) = @_;
    my $out = '';
    while ($body =~ /\A([0-9a-fA-F]+)[^\r\n]*\r\n/) {
        my $len = hex($1);
        $body = substr($body, $+[0]);
        last if $len == 0;
        $out .= substr($body, 0, $len);
        $body = substr($body, $len + 2);    # chunk + trailing CRLF
    }
    return $out;
}

# One GET; prints "<label>: <code> <body>". Returns true on HTTP 200.
sub check {
    my ($label, $host, $port, $path, $token) = @_;
    my $sock = IO::Socket::INET->new(
        PeerHost => $host,
        PeerPort => $port,
        Proto    => 'tcp',
        Timeout  => 15,
    );
    unless ($sock) {
        warn "$label: agent unreachable at $host:$port: $@\n";
        return 0;
    }
    my $auth = (defined $token && length $token)
        ? "Authorization: Bearer $token\r\n" : '';
    print {$sock} "GET $path HTTP/1.1\r\n"
                . "Host: $host:$port\r\n"
                . $auth
                . "Connection: close\r\n\r\n"
        or do { warn "$label: sending request: $!\n"; return 0 };

    local $/;
    my $raw = <$sock>;
    close $sock;
    unless (defined $raw && $raw =~ /\AHTTP\/[0-9.]+ ([0-9]{3})[^\r\n]*\r\n(.*?)\r\n\r\n(.*)\z/s) {
        warn "$label: malformed HTTP response\n";
        return 0;
    }
    my ($code, $headers, $body) = ($1, $2, $3);
    $body = dechunk($body) if $headers =~ /^Transfer-Encoding:.*chunked/mi;
    $body =~ s/\A\s+//;
    $body =~ s/\s+\z//;
    print "$label: $code $body\n";
    return $code == 200;
}

my $url   = $ENV{SVP_AGENT_URL} // 'http://127.0.0.1:8787';
my $token = $ENV{SVP_AGENT_TOKEN};
my ($host, $port, $prefix) = eval { parse_base($url) };
if ($@) { warn $@; exit 1; }

my $ok = check('health', $host, $port, "$prefix/api/health", undef); # public
$ok = check('status', $host, $port, "$prefix/api/status", $token) && $ok;
exit($ok ? 0 : 1);
