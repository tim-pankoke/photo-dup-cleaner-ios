#!/usr/bin/env bash
# check-no-network.sh [<dir>...] fails when the Swift code in the directories,
# by default App/ and Core/ of this repo, uses a way to open a network
# connection, which the app does not; the rule, and what it allows, are in
# CLAUDE.md, Conventions. make check runs it.
#
# The ways are the rows of the table at the top of the awk program below, and
# those of spec 0001, "No network", are among them. It looks for them outside
# comments, and names each one it finds as <file>:<line>: <way>: <what it
# found>. It knows no other way, such as CloudKit or Data(contentsOf:) with a
# URL on the web. A new way gets a row in the table and a test in
# check-no-network_test.sh; CLAUDE.md points to the table and lists no way.
set -euo pipefail

if [ $# -eq 0 ]; then
  cd "$(dirname "$0")/../.."
  set -- App Core
fi

files=()
for dir in "$@"; do
  [ -d "$dir" ] || { echo "no directory $dir to check" >&2; exit 1; }
  # A hidden directory, such as the builds SwiftPM keeps in .build/, holds no
  # code of the repo's. The directory itself may lie in one, as a worktree
  # under .claude/worktrees/ does.
  while IFS= read -r -d '' file; do files+=("$file"); done < <(
    find "$dir" -mindepth 1 -name '.*' -prune -o -name '*.swift' -type f -print0 | sort -z
  )
done
# The bash of macOS, 3.2, calls an empty array unbound.
[ ${#files[@]} -gt 0 ] || exit 0

awk '
  # The ways to open a network connection, a row each: the name the check
  # reports it by, then regexes, "" for none, of the modules whose import
  # counts, of the names of its API, and of its functions that count only
  # where the code calls them as no method, so that a method that is only
  # named so passes. A name counts as the first way it matches.
  function way(what, modules, names, functions) {
    label[++ways] = what
    imported[ways] = modules
    named[ways] = names
    called[ways] = functions
  }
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

  function report(what) { print FILENAME ":" FNR ": " what > "/dev/stderr"; found++ }

  # free_call(i) tells whether word[i] of the line is a call of a function that
  # is no method, though it may be named by its module, as Darwin.socket() is.
  function free_call(i,    before) {
    before = substr(line, 1, at[i] - 1)
    return substr(line, at[i] + length(word[i])) ~ /^[ \t]*\(/ &&
      (before !~ /\.$/ || before ~ /(^|[^A-Za-z0-9_.])(Darwin|Glibc)\.$/)
  }

  # uncommented(line) is the line with each character of a comment turned into
  # a space, so that the columns stay. It reads Swift as far as comments and
  # string literals go, so that a // in a string opens no comment; a regex
  # literal that holds a quote would mislead it. A line goes on where the one
  # before it left off: in the code, a block comment, a string or an
  # interpolation. They nest, so they are a stack: kind[top] is "code",
  # "block" (a comment, which nests too, depth[top] deep) or "string" (closed
  # by quote[top] and hashes[top], the # of a raw string). An interpolation is
  # "code" that ends where its parentheses, parens[top] of them open, close.
  function uncommented(line,    out, i, c, two, h, q, j) {
    out = ""
    i = 1
    while (i <= length(line)) {
      c = substr(line, i, 1)
      two = substr(line, i, 2)
      if (kind[top] == "block") {
        if (two == "/*") { depth[top]++; out = out "  "; i += 2 }
        else if (two == "*/") { if (--depth[top] == 0) top--; out = out "  "; i += 2 }
        else { out = out " "; i++ }
        continue
      }
      if (kind[top] == "string") {
        h = hashes[top]
        q = quote[top]
        # An escape is a backslash and the hashes of the string. \( opens an
        # interpolation; any other escape covers the character after it.
        if (substr(line, i, 1 + length(h)) == "\\" h) {
          out = out "\\" h
          i += 1 + length(h)
          if (substr(line, i, 1) == "(") { kind[++top] = "code"; parens[top] = 1 }
          out = out substr(line, i, 1)
          i++
        } else if (substr(line, i, length(q h)) == q h) { out = out q h; i += length(q h); top-- }
        else { out = out c; i++ }
        continue
      }
      if (two == "//") { while (i++ <= length(line)) out = out " "; break }
      if (two == "/*") { kind[++top] = "block"; depth[top] = 1; out = out "  "; i += 2; continue }
      if (match(substr(line, i), /^[#]*"/)) {
        h = substr(line, i, RLENGTH - 1)
        q = substr(line, i + length(h), 3) == "\"\"\"" ? "\"\"\"" : "\""
        kind[++top] = "string"; hashes[top] = h; quote[top] = q
        out = out h q
        i += length(h q)
        continue
      }
      if (top > 1 && c == "(") parens[top]++
      if (top > 1 && c == ")" && --parens[top] == 0) top--
      out = out c
      i++
    }
    # A string that opens with one quote ends with its line, as Swift wants it
    # closed there, and so does all that is open in it.
    for (j = 1; j <= top; j++) if (kind[j] == "string" && quote[j] == "\"") { top = j - 1; break }
    return out
  }

  FNR == 1 { top = 1; kind[top] = "code" }
  {
    line = uncommented($0)
    # The words of the code, in order, and the column each starts at.
    n = split("", word)
    rest = line
    column = 0
    while (match(rest, /[A-Za-z0-9_]+/)) {
      word[++n] = substr(rest, RSTART, RLENGTH)
      at[n] = column + RSTART
      column += RSTART + RLENGTH - 1
      rest = substr(rest, RSTART + RLENGTH)
    }
    for (i = 1; i <= n; i++) {
      # import [<kind>] <module>[.<declaration>]: the module is no word of its own.
      if (word[i] == "import") {
        if (word[i + 1] ~ /^(typealias|struct|class|enum|protocol|let|var|func)$/) i++
        module = word[++i]
        for (k = 1; k <= ways; k++)
          if (imported[k] != "" && module ~ imported[k]) { report(label[k] ": import " module); break }
        continue
      }
      for (k = 1; k <= ways; k++)
        if ((named[k] != "" && word[i] ~ named[k]) || (called[k] != "" && word[i] ~ called[k] && free_call(i))) {
          report(label[k] ": " word[i])
          break
        }
    }
  }
  END {
    if (!found) exit 0
    print "The app opens no network connection of its own (CLAUDE.md, Conventions)." > "/dev/stderr"
    exit 1
  }
' "${files[@]}"
