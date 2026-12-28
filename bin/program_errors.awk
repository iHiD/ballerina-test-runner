# Synopsis:
# Turn the errors in the compiler's output or the program's error output into
# error_raised and error_frame_added events, one per line on the output.

# Usage:
# awk -v mode=compile -v entry=main.bal -f bin/program_errors.awk compiler-output
#   One event for each error the compiler printed, such as
#   ERROR [main.bal:(2:17,2:22)] incompatible types: expected 'int', found 'string'
#   An error in another file, such as the world's library, keeps its file and leaves out its line,
#   so the caller marks no line of the entry file for it.
#   If any of them is a syntax error, only the first syntax error is sent,
#   because the compiler's other errors often follow from it.
# awk -v mode=runtime -v entry=main.bal -f bin/program_errors.awk error-output
#   The error that stopped the program, then the places in the entry file that were running, such as
#   error: {ballerina/lang.array}IndexOutOfRange {"message":"array index out of range: index: 5, size: 2"}
#   	at exercism.solution.0:inner(main.bal:2)
#   	   exercism.solution.0:main(main.bal:11)

# Awks differ in how gsub reads a backslash in the replacement, so this builds the result one character at a time.
function escape(field,    out, i, c) {
    out = ""
    for (i = 1; i <= length(field); i++) {
        c = substr(field, i, 1)
        if (c == "\\") out = out "\\\\"
        else if (c == "\t") out = out "\\t"
        else if (c == "\r") out = out "\\r"
        else if (c == "\n") out = out "\\n"
        else out = out c
    }
    return out
}

# The compiler prints no code, so a syntax error is told apart by its message, such as
# "missing semicolon token" or "invalid token 'if'".
function is_syntax(message) {
    return message ~ /^missing / || message ~ /^invalid token/ || message ~ /^extraneous / || message ~ /^unterminated /
}

# Returns the text of "message" in the error's detail, which the runtime prints as JSON.
function detail_message(detail,    at, i, c, out) {
    at = index(detail, "\"message\":\"")
    if (at == 0) return ""
    out = ""
    for (i = at + 11; i <= length(detail); i++) {
        c = substr(detail, i, 1)
        if (c == "\\") {
            i++
            c = substr(detail, i, 1)
            if (c == "n") c = "\n"
            else if (c == "t") c = "\t"
            else if (c == "r") c = "\r"
        } else if (c == "\"") {
            break
        }
        out = out c
    }
    return out
}

mode == "compile" && /^ERROR \[[^]]*:\([0-9]+:[0-9]+,[0-9]+:[0-9]+\)\] / {
    errors++
    place = substr($0, 8, index($0, "] ") - 8)
    files[errors] = substr(place, 1, index(place, ":(") - 1)
    span = substr(place, index(place, ":(") + 2)
    sub(/\)$/, "", span)
    split(span, ends, ",")
    split(ends[1], start, ":")
    split(ends[2], finish, ":")
    lines[errors] = start[1]
    start_columns[errors] = start[2]
    end_lines[errors] = finish[1]
    end_columns[errors] = finish[2]
    messages[errors] = substr($0, index($0, "] ") + 2)
    raws[errors] = $0
    if (!first_syntax && is_syntax(messages[errors])) first_syntax = errors
    next
}

mode == "compile" && !/^WARNING / && !/^error: compilation contains errors$/ && !/^Compiling source/ && !/^\t/ && NF {
    other = other (other == "" ? "" : "\n") $0
}

# Each error the program raises starts its own block, so the last block is the one that stopped it.
mode == "runtime" && /^error: / {
    head = substr($0, 8)
    raw = $0
    frames = 0
    in_error = 1
    next
}

mode == "runtime" && in_error && /^\t(at |   )/ {
    raw = raw "\n" $0
    if (match($0, /\([^()]*:[0-9]+\)$/)) {
        place = substr($0, RSTART + 1, RLENGTH - 2)
        line = place
        sub(/.*:/, "", line)
        sub(/:[0-9]+$/, "", place)
        if (place == entry) {
            name = $0
            sub(/^\t(at |   )/, "", name)
            sub(/\(.*/, "", name)
            # The module, such as exercism.solution.0, comes before the first colon.
            sub(/^[^:]*:/, "", name)
            frames++
            frame_lines[frames] = line
            frame_names[frames] = name
        }
    }
    next
}

mode == "runtime" && in_error {
    in_error = 0
}

END {
    if (mode == "compile") {
        for (i = 1; i <= errors; i++) {
            if (first_syntax && i != first_syntax) continue
            kind = is_syntax(messages[i]) ? "syntax" : "compile"
            if (files[i] != entry) {
                print "@error_raised\t" kind "\t\t\t" escape(messages[i]) "\tfile\t" escape(files[i]) "\traw\t" escape(raws[i])
                continue
            }
            print "@error_raised\t" kind "\t" lines[i] "\t\t" escape(messages[i]) "\tfile\t" escape(files[i]) \
                "\tstart_column\t" start_columns[i] "\tend_line\t" end_lines[i] "\tend_column\t" end_columns[i] "\traw\t" escape(raws[i])
        }
        if (errors == 0 && other != "") print "@error_raised\tcompile\t\t\t" escape(other)
    }
    if (mode == "runtime" && head != "") {
        # A language error names its type after its module, as {ballerina/lang.array}IndexOutOfRange,
        # and gives its message in the detail. Any other error prints its own message and detail.
        type = ""
        message = head
        if (match(head, /^\{[^}]*\}[^ ]+/)) {
            type = substr(head, RSTART, RLENGTH)
            sub(/^\{[^}]*\}/, "", type)
            detail = substr(head, RLENGTH + 2)
            message = detail_message(detail)
            if (message == "") message = detail
        }
        line = frames > 0 ? frame_lines[1] : ""
        event = "@error_raised\truntime\t" line "\t" escape(type) "\t" escape(message)
        if (frames > 0) event = event "\tfile\t" entry
        print event "\traw\t" escape(raw)
        for (i = 1; i <= frames; i++) {
            print "@error_frame_added\t" frame_lines[i] "\t" entry "\t" escape(frame_names[i])
        }
    }
}
