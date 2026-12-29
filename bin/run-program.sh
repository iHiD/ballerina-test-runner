#!/usr/bin/env sh

# Synopsis:
# Run the program in a folder once, after bin/build-program.sh has built it.

# Arguments:
# $1: path to the folder that holds the program

# Environment:
# INTEROP_CALLS and INTEROP_REPLIES are the paths of two named pipes, set by the caller.
# The program inherits them, and its library uses them to talk to the caller.

# Output:
# The program's output, error output and exit code.
# If the program stops with an error, the script also sends an error_raised event
# to the caller, then an error_frame_added event for each place in main.bal that was running.

# Example:
# INTEROP_CALLS=/tmp/calls INTEROP_REPLIES=/tmp/replies ./bin/run-program.sh path/to/program/folder/

if [ -z "$1" ]; then
    echo "usage: ./bin/run-program.sh path/to/program/folder/" >&2
    exit 1
fi

# The program inherits this open end of the calls pipe, so a caller that reads
# the pipe until it closes also reads the program's calls.
if [ -n "${INTEROP_CALLS:-}" ]; then
    exec 9> "${INTEROP_CALLS}"
    printf '@launched\tprograms.stdout\tprograms.executed_lines\tprograms.structured_errors\tprograms.stdout_per_line\n' >&9
fi

runner_dir=$(cd "$(dirname "$0")/.." && pwd)

cd "$1" || exit 1

# The jar is named after the package in Ballerina.toml.
set -- target/bin/*.jar
if [ ! -f "$1" ]; then
    echo "$(pwd) has no built program. Run bin/build-program.sh first." >&2
    exit 1
fi

# line-trace.jar rewrites the classes compiled from main.bal as they load, so they report each line
# they run and each variable they change.
# stdout-per-line.jar replaces System.out before the program starts, so each print is also sent
# to the caller with the line of main.bal that printed it.
# The program's error output goes through a file, so the error that stopped it can be read from it.
# Only the end of a long error output is kept. When the caller stops the program with TERM,
# this script and the tail outlive it, so what the program wrote still reaches the error output.
error_output=$(mktemp)
exit_code_file=$(mktemp)
trap true TERM
{
    { java -javaagent:/opt/test-runner/line-trace.jar=main.bal -javaagent:/opt/test-runner/stdout-per-line.jar=main.bal -jar "$1"; echo $? > "${exit_code_file}"; } 2>&1 1>&3 3>&- |
        (trap '' TERM; exec tail -c 1048576 > "${error_output}")
} 3>&1
exit_code=$(cat "${exit_code_file}")
cat "${error_output}" >&2

if [ -n "${exit_code}" ] && [ "${exit_code}" -ne 0 ] && [ -n "${INTEROP_CALLS:-}" ]; then
    awk -v mode=runtime -v entry=main.bal -f "${runner_dir}/bin/program_errors.awk" "${error_output}" >&9
fi
rm "${error_output}" "${exit_code_file}"
exit "${exit_code:-143}"
