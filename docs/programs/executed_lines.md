# Program runs: `executed_lines`

When `bin/run-program.sh` runs a program built by `bin/build-program.sh`, the caller is told each line of `main.bal` as it runs.
A caller can use the lines to play the run back one line at a time.

## The events

An event is one line on the calls pipe, made of fields separated by tabs.
The first field is `@` and the event's name.
An event gets no reply.
Calls and events share one pipe, so the caller reads them in the order they happened.

| Event | Fields | When |
|---|---|---|
| `@line_started` | The line | Before each line of `main.bal` runs |
| `@variable_changed` | The line that made the change, the variable's name, its value | Once for each local variable or parameter that a line changed |
| `@lines_stopped` | The line | After 10,000 `@line_started` events |

- Inside a field, a tab is written `\t`, a new line `\n`, a carriage return `\r` and a backslash `\\`.
- The changes a line made are sent before the next `@line_started` of the same function call, or before the function returns.
  So a change made by a function's last line arrives before the function returns.
- If a line calls a function and then sets a variable from the result, the change arrives after the called function's lines, and it names the calling line.
- A function's parameters are sent as changes on the function's first line, straight after its `@line_started`.
- No event carries a depth.
- Each value is text, cut at 100 characters, in the form Ballerina writes it in code.
  A string shows as `"maze"`, a list as `[1,2]`, a map or record as `{"a":1}`, a decimal as `1.25d`, and a function as its type.
  An object shows its class and fields, as `Counter {count: 1}`.
- After `@lines_stopped` the program carries on with no more line or variable events, and its calls still reach the caller.

For example, `program-tests/lines/main.bal` sends the lines in `program-tests/lines/expected_calls.txt`.
In this part of it, line 11 is `int total = walk(2);`, and lines 1 to 8 are `walk`:

```
@line_started	11
@line_started	2
@variable_changed	2	count	2
@variable_changed	2	moved	0
@line_started	3
@variable_changed	3	i	0
@line_started	4
move	4
...
@line_started	7
@variable_changed	11	total	2
```

## How it works

Ballerina compiles `main.bal` to JVM classes, which keep the line numbers and the names of local variables.
`bin/run-program.sh` starts the program with `line-trace.jar` as a Java agent.
The agent rewrites the classes compiled from `main.bal` as they load, and inserts the calls that report each line.
Read [line-trace/README.md](../../line-trace/README.md) for how the rewriter works.
The Dockerfile builds the jar from `line-trace/`.

Ballerina's classes need a few changes from the Java runners' copy of `line-trace/`.
Each change applies only to a source file whose name ends in `.bal`, apart from the first, which is safe for every language:

- jBallerina sets every local to 0 or null when a function starts, and starts a variable's scope before its first real store.
  The rewriter counts a variable from just after its first store after the function's first line, so a variable shows its real first value.
- jBallerina gives `main`'s declaration line and each closing `}` a line number.
  The rewriter reads `main.bal` from the program's folder and sends no `@line_started` for those lines.
- jBallerina also gives `main.bal` as the source of classes it generates, such as the wrapper of an anonymous function.
  The rewriter leaves out a class whose name has a `$` in it, unless it is an object's class in the `values` package, which holds the student's methods.
- `self` in an object's method is left out.
- Ballerina's values are formatted by the Ballerina runtime, through reflection.

## What it leaves out

- Only `main.bal` is traced.
  Other files run untraced.
- A field is not a local variable, so a method that changes a field of its own object shows no change on that line.
  The change shows on the caller's line if the caller holds the object in a variable.
  Module-level variables never show.
- A variable that goes out of scope on the line that sets it, such as one declared on the last line of a block, isn't sent.
- Several statements on one line make one `@line_started`.
- Workers and `start` run on other strands, so their events would mix with the main strand's.
  This has not been tried.

## What it costs

These were measured in the image on a Mac, with the test's shell loop reading the pipe, so they vary from run to run.

- A short program runs about 0.08 seconds slower.
- A full trace of 10,000 lines adds about 0.8 seconds, most of which is the shell loop reading the pipe one byte at a time.
