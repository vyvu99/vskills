#!/usr/bin/env perl
# deadline.pl <seconds> <command...>: run in an own process group and kill the whole group on
# timeout. timeout(1) is missing on stock macOS, and alarm+exec kills only the parent, leaving
# children holding the output pipe.
use strict;
use warnings;
my $seconds = shift;
my $pid = fork() // die "fork: $!";
if (!$pid) { setpgrp(0, 0); exec @ARGV or exit 127 }
setpgrp($pid, $pid);
# TERM first so a nested deadline.pl can take down its own group, then KILL
my $stop = sub { kill 'TERM', -$pid; select(undef, undef, undef, 0.3); kill 'KILL', -$pid; exit 124 };
local $SIG{ALRM} = $stop;
local $SIG{TERM} = $stop;
local $SIG{INT} = $stop;
alarm $seconds;
waitpid $pid, 0;
exit($? & 127 ? 1 : $? >> 8);
