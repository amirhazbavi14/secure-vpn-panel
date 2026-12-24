#!/usr/bin/env perl
# Secure VPN Panel - complete Perl client for the agent API.
# Core modules only: HTTP::Tiny (core since Perl 5.14) + JSON::PP (core).
# Subcommands: health, status, peers, logs,
#   add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
#   sub <token> [plain|clash|singbox], --help
# Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
# (Bearer for /api/* except public health; never printed).
# HTTPS needs IO::Socket::SSL (not core); plain HTTP to the local agent
# works with core Perl alone. Exit: 0 ok, 1 failure, 2 usage error.
use strict;
use warnings;
use HTTP::Tiny ();
use JSON::PP ();

my $base  = $ENV{SVP_AGENT_URL} // 'http://127.0.0.1:8787';
$base =~ s{/+$}{};
my $token = $ENV{SVP_AGENT_TOKEN} // '';
my $http  = HTTP::Tiny->new(timeout => 15, agent => 'svp-perl-client/2.1');
my $json  = JSON::PP->new->canonical->pretty;

my $USAGE = <<'EOF';
Usage: status.pl <command> [args]
  health | status | peers | logs
  add-peer <pubkey> <allowed-ips> [name]
  remove-peer <pubkey>
  sub <token> [plain|clash|singbox]
  --help
Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
EOF

sub urlencode {
    my ($s) = @_;
    $s =~ s/([^A-Za-z0-9._~-])/sprintf('%%%02X', ord $1)/ge;
    return $s;
}

sub request {
    my ($method, $path, $auth, $payload) = @_;
    if ($auth && $token eq '') {
        print STDERR "error: SVP_AGENT_TOKEN is not set (required for this command)\n";
        return 2;
    }
    my %headers = (Accept => 'application/json');
    $headers{Authorization} = "Bearer $token" if $auth;
    my %opts = (headers => \%headers);
    if (defined $payload) {
        $headers{'Content-Type'} = 'application/json';
        $opts{content} = JSON::PP->new->encode($payload);
    }
    my $res = $http->request($method, $base . $path, \%opts);
    if ($res->{status} == 599) {    # HTTP::Tiny transport error
        print STDERR "error: cannot reach agent at $base: $res->{content}";
        return 1;
    }
    my $shown = $res->{content} // '';
    $shown =~ s/\n\z//;
    if (my $decoded = eval { JSON::PP->new->decode($shown) }) {
        $shown = $json->encode($decoded);
        $shown =~ s/\n\z//;
    }
    if ($res->{success}) { print "$shown\n" if $shown ne ''; return 0; }
    (my $clean = $path) =~ s/\?.*//s;
    print STDERR "error: $method $clean -> HTTP $res->{status}\n";
    print STDERR "$shown\n" if $shown ne '';
    return 1;
}

my ($cmd, @args) = @ARGV;
if (!defined $cmd || $cmd =~ /\A(-h|--help|help)\z/) {
    print $USAGE;
    exit(defined $cmd ? 0 : 2);
}
my $code;
if    ($cmd eq 'health' && !@args) { $code = request('GET', '/api/health', 0) }
elsif ($cmd =~ /\A(status|peers|logs)\z/ && !@args) {
    $code = request('GET', "/api/$cmd", 1);
}
elsif ($cmd eq 'add-peer' && (@args == 2 || @args == 3)) {
    my %payload = (public_key => $args[0], allowed_ips => $args[1]);
    $payload{name} = $args[2] if @args == 3;
    $code = request('POST', '/api/peers', 1, \%payload);
}
elsif ($cmd eq 'remove-peer' && @args == 1) {
    $code = request('DELETE', '/api/peers/' . urlencode($args[0]), 1);
}
elsif ($cmd eq 'sub' && (@args == 1 || @args == 2)) {
    my $fmt = $args[1] // 'plain';
    if ($fmt !~ /\A(plain|clash|singbox)\z/) {
        print STDERR "error: format must be plain, clash or singbox\n";
        exit 2;
    }
    $code = request('GET', '/sub/' . urlencode($args[0]) . "?format=$fmt", 0);
}
else { print STDERR $USAGE; exit 2; }
exit $code;
