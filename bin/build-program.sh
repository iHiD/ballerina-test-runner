#!/usr/bin/env sh

# Synopsis:
# Build the program in a folder once, so bin/run-program.sh can run it any number of times.

# Arguments:
# $1: path to the folder that holds the program: a Ballerina package with main.bal and Ballerina.toml

# Output:
# The compiler's error output and exit code.
# The built program is left in the folder's target/bin folder.

# Example:
# ./bin/build-program.sh path/to/program/folder/

if [ -z "$1" ]; then
    echo "usage: ./bin/build-program.sh path/to/program/folder/" >&2
    exit 1
fi

if [ -n "${INTEROP_CALLS:-}" ]; then
    printf '@launched\tprograms.stdout\tprograms.stdout_per_line\n' > "${INTEROP_CALLS}"
fi

cd "$1" || exit 1

# The compiler writes its progress to stdout, and its errors and warnings to stderr.
exec bal build --offline > /dev/null
