# shellcheck shell=bash
# Sourced by the checks that fail where the Swift code of the repo uses a way
# to do what the app does not do: check-no-network.sh, for a way to open a
# network connection, and check-read-only.sh, for a way to change the photo
# library.
#
# check_swift_ways [--simulator-code-passes] <ways> <rule> [<dir>...] fails
# when the Swift code in the directories, by default App/ and Core/ of this
# repo, uses one of the ways, outside comments, and names each one it finds as
# <file>:<line>: <way>: <what it found>, then the rule. <ways> is awk code that
# names each way with a call of way() in a BEGIN block: its table. A call of
# exempt() there lets one use of a way pass in one file, as the one deletion
# request in the PhotoKit adapter passes check-read-only.sh.
#
# With --simulator-code-passes, code that only builds for the simulator
# compile passes: that of #if and #elseif targetEnvironment(simulator), also
# joined to other conditions by &&, as in DEBUG && targetEnvironment(simulator),
# and of the branches after #if !targetEnvironment(simulator), also where other
# conditions lie within it. Code of debug builds alone is no such code, as the
# User's iPhone runs a debug build. A condition that names the simulator among
# others joined by ||, which a build for a device may compile, counts as one
# that a build for a device compiles, and so does any it reads no further,
# such as one in parentheses.
check_swift_ways() {
  local simulator_passes=0
  if [ "$1" = --simulator-code-passes ]; then
    simulator_passes=1
    shift
  fi
  local ways=$1 rule=$2
  shift 2
  if [ $# -eq 0 ]; then
    cd "$(dirname "${BASH_SOURCE[0]}")/../../.."
    set -- App Core
  fi

  local files=() dir file
  for dir in "$@"; do
    [ -d "$dir" ] || { echo "no directory $dir to check" >&2; return 1; }
    # A hidden directory, such as the builds SwiftPM keeps in .build/, holds
    # no code of the repo's. The directory itself may lie in one, as a
    # worktree under .claude/worktrees/ does.
    while IFS= read -r -d '' file; do files+=("$file"); done < <(
      find "$dir" -mindepth 1 -name '.*' -prune -o -name '*.swift' -type f -print0 | sort -z
    )
  done
  # The bash of macOS, 3.2, calls an empty array unbound.
  [ ${#files[@]} -gt 0 ] || return 0

  awk -v rule="$rule" -v simulator_passes="$simulator_passes" "$ways"'
  # way(what, modules, names, functions) is a row of the table: the name the
  # check reports the way by, then regexes, "" for none, of the modules whose
  # import counts, of the names of its API, and of its functions that count
  # only where the code calls them as no method, so that a method that is only
  # named so passes. A name counts as the first way it matches.
  function way(what, modules, names, functions) {
    label[++ways] = what
    imported[ways] = modules
    named[ways] = names
    called[ways] = functions
  }

  # exempt(path, what, code, times) lets the way named what pass the first
  # times it is found in the file whose path ends in path, at whole
  # directories, where the code from the name found on matches the regex
  # code, such as one call of a function: each use after them is reported.
  function exempt(path, what, code, times) {
    exempt_path[++exemptions] = path
    exempt_way[exemptions] = what
    exempt_code[exemptions] = code
    exempt_times[exemptions] = times
  }

  # exempted(k, i) tells whether the use of way k that word[i] of the line is
  # passes, as one that exempt() lets pass, and counts it.
  function exempted(k, i,    e, file) {
    file = "/" FILENAME
    for (e = 1; e <= exemptions; e++) {
      if (exempt_way[e] != label[k] || exempt_used[e] >= exempt_times[e]) continue
      if (substr(file, length(file) - length(exempt_path[e])) != "/" exempt_path[e]) continue
      if (substr(line, at[i]) !~ exempt_code[e]) continue
      exempt_used[e]++
      return 1
    }
    return 0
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

  # for_the_simulator(condition) tells whether a condition of #if holds in
  # builds for the simulator alone: targetEnvironment(simulator), alone or
  # joined to others by &&.
  function for_the_simulator(condition,    term, terms, i) {
    if (condition ~ /\|\|/) return 0
    terms = split(condition, term, /&&/)
    for (i = 1; i <= terms; i++) {
      gsub(/^[ \t]+|[ \t]+$/, "", term[i])
      if (term[i] == "targetEnvironment(simulator)") return 1
    }
    return 0
  }

  # directive(code) tells whether the line of code, without its comments, is a
  # directive of conditional compilation, #if, #elseif, #else or #endif, and
  # follows it. blocks is how many #if blocks the lines below lie in:
  # simulated[b] tells whether the branch of block b that they lie in is
  # compiled in builds for the simulator alone, and negated[b] whether block b
  # opened with #if !targetEnvironment(simulator), after which every branch is.
  function directive(code,    keyword, condition) {
    if (!match(code, /^[ \t]*#(if|elseif|else|endif)([ \t]|$)/)) return 0
    keyword = substr(code, 1, RLENGTH)
    gsub(/[ \t#]/, "", keyword)
    condition = substr(code, RLENGTH + 1)
    gsub(/^[ \t]+|[ \t]+$/, "", condition)
    if (keyword == "if") {
      blocks++
      simulated[blocks] = for_the_simulator(condition)
      negated[blocks] = condition == "!targetEnvironment(simulator)"
    } else if (keyword == "elseif") simulated[blocks] = negated[blocks] || for_the_simulator(condition)
    else if (keyword == "else") simulated[blocks] = negated[blocks]
    else if (blocks > 0) blocks--
    return 1
  }

  # in_simulator_code() tells whether the lines lie in a branch, of any
  # block, that builds for the simulator alone compile.
  function in_simulator_code(    b) {
    for (b = 1; b <= blocks; b++) if (simulated[b]) return 1
    return 0
  }

  FNR == 1 { top = 1; kind[top] = "code"; blocks = 0 }
  {
    # A line that starts in a comment or a string is no directive.
    starts_in_code = top == 1
    line = uncommented($0)
    if (starts_in_code && directive(line)) next
    if (simulator_passes && in_simulator_code()) next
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
          if (!exempted(k, i)) report(label[k] ": " word[i])
          break
        }
    }
  }
  END {
    if (!found) exit 0
    print rule > "/dev/stderr"
    exit 1
  }
  ' "${files[@]}"
}
