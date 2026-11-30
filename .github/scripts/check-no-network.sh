#!/usr/bin/env bash
# check-no-network.sh [<dir>...] fails when the Swift code in the directories,
# by default App/ and Core/ of this repo, uses a way to open a network
# connection, which the app does not; the rule, and what it allows, are in
# CLAUDE.md, Conventions. make check runs it.
#
# The ways are the rows of the table below, and those of spec 0001, "No
# network", are among them. It looks for them outside comments, in debug
# builds' code too, and names each one it finds as <file>:<line>: <way>: <what
# it found> (lib/swift-ways.sh). It knows no other way, such as CloudKit or
# Data(contentsOf:) with a URL on the web. A new way gets a row in the table
# and a test in check-no-network_test.sh; CLAUDE.md points to the table and
# lists no way.
set -euo pipefail

source "$(dirname "$0")/lib/swift-ways.sh"

# The ways to open a network connection, a row each, as way() in
# lib/swift-ways.sh takes it.
ways='
  BEGIN {
    way("URL loading", "", "URL(Session|Request)|^AsyncImage", "")
    way("the Network framework", "^Network$", "^NW[A-Z]", "")
    way("CFNetwork", "^CFNetwork$", "^k?CF(Network|HTTP|Host|NetService|FTP|StreamCreatePairWithSocket|(Read|Write)StreamCreate(WithFTPURL|For(Streamed)?HTTPRequest))", "")
    way("a socket", "", "^(sockaddr|CFSocket|getStreamsToHost|SocketPort)|^((AF|PF)_INET6?|SOCK_(STREAM|DGRAM|RAW)|getaddrinfo|gethostby(name|name2|addr))$", "^socket$")
    way("Bonjour", "", "^NetService", "")
    way("a web view", "^(WebKit|SafariServices)$", "^(WKWebView|UIWebView|SFSafariViewController|SFAuthenticationSession|ASWebAuthenticationSession)", "")
    way("a map", "^MapKit$", "", "")
    way("a geocoder", "", "^CLGeocoder", "")
  }
'

check_swift_ways "$ways" 'The app opens no network connection of its own (CLAUDE.md, Conventions).' "$@"
