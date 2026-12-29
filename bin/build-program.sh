#!/usr/bin/env sh

# Synopsis:
# Build the program in a folder once, so bin/run-program.sh can run it any number of times.

# Arguments:
# $1: path to the folder that holds the program: a Ballerina package with main.bal and Ballerina.toml

# Output:
# The compiler's error output and exit code.
# The built program is left in the folder's target/bin folder.
# If the build fails, the script also sends an error_raised event to the caller for each error.

# Example:
# ./bin/build-program.sh path/to/program/folder/

if [ -z "$1" ]; then
    echo "usage: ./bin/build-program.sh path/to/program/folder/" >&2
    exit 1
fi

if [ -n "${INTEROP_CALLS:-}" ]; then
    printf '@launched\tprograms.stdout\tprograms.executed_lines\tprograms.structured_errors\tprograms.stdout_per_line\n' > "${INTEROP_CALLS}"
fi

runner_dir=$(cd "$(dirname "$0")/.." && pwd)

cd "$1" || exit 1

# The compiler writes its progress to stdout, and its errors and warnings to stderr.
compiler_output=$(mktemp)
bal build --offline > /dev/null 2> "${compiler_output}"
exit_code=$?
cat "${compiler_output}" >&2

if [ "${exit_code}" -ne 0 ] && [ -n "${INTEROP_CALLS:-}" ]; then
    awk -v mode=compile -v entry=main.bal -f "${runner_dir}/bin/program_errors.awk" "${compiler_output}" > "${INTEROP_CALLS}"
fi
rm "${compiler_output}"
exit "${exit_code}"
