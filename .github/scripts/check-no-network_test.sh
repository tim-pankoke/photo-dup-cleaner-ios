#!/usr/bin/env bash
# Tests check-no-network.sh on trees of Swift code written here, on a repo of
# its own, and on this repo itself. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"

# tree <file> <code>: a fresh tree in $tmp/tree that holds one file, at the
# path <file> below it, with <code> as its text.
tree() {
  rm -rf "$tmp/tree"
  mkdir -p "$(dirname "$tmp/tree/$1")"
  printf '%s\n' "$2" >"$tmp/tree/$1"
}
# scanned [<dir>...]: the check on the directories, $tmp/tree when none is
# given, with its stderr in $tmp/stderr.
scanned() { bash "$here/check-no-network.sh" "${@:-$tmp/tree}" 2>"$tmp/stderr"; }

tree Sources/Upload.swift $'import Foundation\n\nlet session = URLSession.shared'
check "URLSession in code fails" fails scanned
check "the failure names the file, the line and what it found" \
  said "$tmp/tree/Sources/Upload.swift:3: URL loading: URLSession"
check "and the rule it breaks" said 'The app opens no network connection of its own (CLAUDE.md, Conventions).'

# finds <code> <finding> [<line>]: the check fails on a file that holds the
# code, and names the finding at the line, its first by default.
finds() {
  tree Sources/Code.swift "$1"
  fails scanned && said "$tmp/tree/Sources/Code.swift:${3:-1}: $2"
}
# ignores <code>: the check passes on a file that holds the code.
ignores() {
  tree Sources/Code.swift "$1"
  scanned
}

check "so does URLRequest" finds 'var request = URLRequest(url: url)' 'URL loading: URLRequest'
check "and a type of either, by its whole name" \
  finds 'let configuration = URLSessionConfiguration.ephemeral' 'URL loading: URLSessionConfiguration'
check "so does an AsyncImage, which loads its URL" \
  finds 'let preview = AsyncImage(url: URL(string: "https://example.com/a.png"))' 'URL loading: AsyncImage'

check "importing the Network framework fails" finds 'import Network' 'the Network framework: import Network'
check "also with an attribute" finds '@preconcurrency import Network' 'the Network framework: import Network'
check "also one declaration of it" \
  finds 'import class Network.NWConnection' 'the Network framework: import Network'
check "so does NWConnection" \
  finds 'let connection = NWConnection(host: "example.com", port: 443, using: .tls)' \
  'the Network framework: NWConnection'
check "and every type of the framework" \
  finds 'let listener = try NWListener(using: .tcp)' 'the Network framework: NWListener'

check "importing CFNetwork fails" finds 'import CFNetwork' 'CFNetwork: import CFNetwork'
check "so does its API" \
  finds 'let host = CFHostCreateWithName(nil, "example.com" as CFString)' 'CFNetwork: CFHostCreateWithName'
check "its streams to a host among it" \
  finds 'CFStreamCreatePairWithSocketToHost(nil, "example.com" as CFString, 443, &input, &output)' \
  'CFNetwork: CFStreamCreatePairWithSocketToHost'
check "and its HTTP" \
  finds 'let message = CFHTTPMessageCreateRequest(nil, method, url, version)' 'CFNetwork: CFHTTPMessageCreateRequest'
check "its Bonjour" \
  finds 'let service = CFNetServiceCreate(nil, domain, kind, name, 443)' 'CFNetwork: CFNetServiceCreate'
check "its FTP" \
  finds 'CFFTPCreateParsedResourceListing(nil, buffer, length, &listing)' 'CFNetwork: CFFTPCreateParsedResourceListing'
check "its own functions" \
  finds 'let settings = CFNetworkCopySystemProxySettings()' 'CFNetwork: CFNetworkCopySystemProxySettings'
check "and its constants" finds 'let version = kCFHTTPVersion1_1' 'CFNetwork: kCFHTTPVersion1_1'
for stream in CFReadStreamCreateWithFTPURL CFWriteStreamCreateWithFTPURL CFReadStreamCreateForHTTPRequest \
  CFReadStreamCreateForStreamedHTTPRequest; do
  check "and its stream $stream" finds "let stream = $stream(nil, source)" "CFNetwork: $stream"
done
check "but a stream of a file passes" ignores 'let stream = CFReadStreamCreateWithFile(nil, file)'

check "opening a socket fails" finds 'let handle = socket(domain, kind, 0)' 'a socket: socket'
check "also by the module's name" finds 'let handle = Darwin.socket(domain, kind, 0)' 'a socket: socket'
check "and by the other module's" finds 'let handle = Glibc.socket(domain, kind, 0)' 'a socket: socket'
check "so does a socket's address" finds 'var address = sockaddr_in()' 'a socket: sockaddr_in'
check "and its family" finds 'let family = AF_INET6' 'a socket: AF_INET6'
for family in AF_INET PF_INET PF_INET6; do
  check "also $family" finds "let family = $family" "a socket: $family"
done
check "and its kind" finds 'let kind = SOCK_STREAM' 'a socket: SOCK_STREAM'
for kind in SOCK_DGRAM SOCK_RAW; do
  check "also $kind" finds "let kind = $kind" "a socket: $kind"
done
check "and looking up a host" finds 'getaddrinfo(host, nil, &hints, &result)' 'a socket: getaddrinfo'
for lookup in gethostbyname gethostbyname2 gethostbyaddr; do
  check "also with $lookup" finds "let entry = $lookup(host)" "a socket: $lookup"
done
check "and a CFSocket" finds 'let handle = CFSocketCreate(nil, family, kind, 0, 0, nil, nil)' 'a socket: CFSocketCreate'
check "and streams to a host" \
  finds 'Stream.getStreamsToHost(withName: "example.com", port: 443, inputStream: &input, outputStream: &output)' \
  'a socket: getStreamsToHost'
check "and a SocketPort" finds 'let port = SocketPort(tcpPort: 8080)' 'a socket: SocketPort'
check "also to a host" \
  finds 'let port = SocketPort(remoteWithTCPPort: 443, host: "example.com")' 'a socket: SocketPort'

check "importing WebKit fails" finds 'import WebKit' 'a web view: import WebKit'
check "so does importing SafariServices" finds 'import SafariServices' 'a web view: import SafariServices'
check "and a WKWebView" finds 'let page = WKWebView(frame: .zero)' 'a web view: WKWebView'
check "and a UIWebView" finds 'let page = UIWebView(frame: .zero)' 'a web view: UIWebView'
check "and an SFSafariViewController" \
  finds 'let browser = SFSafariViewController(url: url)' 'a web view: SFSafariViewController'
check "and a web view that signs in" \
  finds 'let signIn = ASWebAuthenticationSession(url: url, callback: .https(host: "example.com", path: "/done")) { _, _ in }' \
  'a web view: ASWebAuthenticationSession'
check "also the older one" \
  finds 'let signIn = SFAuthenticationSession(url: url, callbackURLScheme: nil) { _, _ in }' \
  'a web view: SFAuthenticationSession'

check "importing MapKit fails, as a map loads from Apple's servers" finds 'import MapKit' 'a map: import MapKit'
check "so does a geocoder, which sends a location there" finds 'let geocoder = CLGeocoder()' 'a geocoder: CLGeocoder'
check "but the other types of CoreLocation pass, such as a Photo's location" \
  ignores $'import CoreLocation\n\nlet place: CLLocation? = photo.location'

check "a Bonjour service fails" \
  finds 'let service = NetService(domain: "local.", type: "_http._tcp.", name: "Probe")' 'Bonjour: NetService'
check "and looking for one" finds 'let browser = NetServiceBrowser()' 'Bonjour: NetServiceBrowser'

session='let session = URLSession.shared'
check "a mention in a comment does not count" ignores '// Uploads with URLSession.'
check "nor in a doc comment" ignores '/// Opens no NWConnection.'
check "nor in a comment after code" ignores 'let isOffline = true  // no URLSession'
check "nor in a block comment" ignores '/* import WebKit */'
check "nor in one over several lines" ignores $'/*\n import WebKit\n URLSession\n */'
check "nor in a block comment within one, as Swift nests them" ignores '/* a /* b */ URLSession */'
check "code after a block comment counts" finds "/* a note */ $session" 'URL loading: URLSession'
check "also after one over several lines" finds $'/*\n a note\n */ '"$session" 'URL loading: URLSession' 3
check "and on the line after a line comment that holds /*" finds $'// a /* b\n'"$session" 'URL loading: URLSession' 2
check "a string that holds // opens no comment" \
  finds "let page = URL(string: \"https://example.com\")!; $session" 'URL loading: URLSession'
check "nor one that holds /*" finds "let marker = \"/*\"; $session" 'URL loading: URLSession'
check "nor one with an escaped quote" finds "let quote = \"\\\"//\"; $session" 'URL loading: URLSession'
check "nor a raw string" finds "let quoted = #\"say \"//\" twice\"#; $session" 'URL loading: URLSession'
check "nor a string over several lines" \
  finds $'let text = """\n  see // and /*\n  """\n'"$session" 'URL loading: URLSession' 4
check "nor a string in an interpolation" \
  finds "let text = \"\\(label(\"//\")) //\"; $session" 'URL loading: URLSession'
check "a comment after a string still does not count" ignores 'let text = "a"  // URLSession'
check "code of debug builds alone counts too, as they open no connection either" \
  finds $'#if DEBUG\n'"$session"$'\n#endif' 'URL loading: URLSession' 2

tree Sources/Scan.swift $'import Foundation\nimport SwiftUI\n\nlet store = URL(fileURLWithPath: "/tmp/store")'
check "a clean tree passes" scanned
check "and says nothing" test ! -s "$tmp/stderr"

tree Sources/Pool.swift 'let handle = pool.socket(for: id)'
check "a method that is only named socket passes" scanned

# iOS may fetch a Photo from iCloud Photos when the app asks PhotoKit for it
# (spec 0001, No network).
check "PhotoKit's own network access passes" \
  ignores $'import Photos\n\nlet thumbnail = PHImageRequestOptions()\nthumbnail.isNetworkAccessAllowed = true\nlet resource = PHAssetResourceRequestOptions()\nresource.isNetworkAccessAllowed = true'

tree README.md 'The app uses no URLSession.'
check "a tree without Swift code passes" scanned

tree .build/out/DerivedSources/test_entry_point.swift "$session"
check "what SwiftPM builds in .build/ is not the code" scanned
tree .swiftpm/Generated.swift "$session"
check "nor is anything in another hidden directory" scanned

check "a directory that does not exist fails, so that a moved one is not left out" \
  fails scanned "$tmp/tree" "$tmp/nowhere"
check "the failure names it" said "no directory $tmp/nowhere"

# A repo of its own, which holds the script, and the library it sources, where
# this repo does, with a use in each of App/ and Core/ and one beside them.
repo=$tmp/repo
mkdir -p "$repo/.github/scripts/lib" "$repo/App/PhotoDupCleaner" "$repo/Core/Sources" "$repo/Tools"
cp "$here/check-no-network.sh" "$repo/.github/scripts/"
cp "$here/lib/swift-ways.sh" "$repo/.github/scripts/lib/"
echo "$session" >"$repo/App/PhotoDupCleaner/Upload.swift"
echo 'import WebKit' >"$repo/Core/Sources/Help.swift"
echo 'import Network' >"$repo/Tools/Probe.swift"
(cd "$tmp" && bash "$repo/.github/scripts/check-no-network.sh" 2>"$tmp/stderr") && status=0 || status=$?
check "without a directory, it checks App/ and Core/ of its repo, from anywhere" test "$status" -ne 0
check "it names the file in App/, by its path in the repo" \
  grep -qxF 'App/PhotoDupCleaner/Upload.swift:1: URL loading: URLSession' "$tmp/stderr"
check "and the one in Core/" said "Core/Sources/Help.swift:1: a web view: import WebKit"
check "and only them" fails said Probe.swift

check "the repo itself passes" bash "$here/check-no-network.sh"
check "make check runs it" \
  grep -qxF 'bash .github/scripts/check-no-network.sh' <(make --no-print-directory -n -C "$here/../.." check)

# The failure points to CLAUDE.md's Conventions for the rule.
conventions=$(section "$here/../../CLAUDE.md" '## Conventions')
check "CLAUDE.md's Conventions state the rule" grep -qF 'The app opens no network connection of its own' <<<"$conventions"
check "and name the check" grep -qF '.github/scripts/check-no-network.sh' <<<"$conventions"
check "and say that it knows only the ways its table lists" \
  grep -qF 'It knows only the ways that its table lists' <<<"$(grep -F 'check-no-network.sh' <<<"$conventions")"

finish
