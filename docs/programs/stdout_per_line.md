# Output (`programs.stdout_per_line`)

For each print to the program's output, the program sends a `stdout_written` event.
Its fields are the line of `main.bal` that printed it and the text.
The line is empty when the print didn't come from `main.bal`.
The caller then knows which calls each piece of output came between.
The text still goes to the program's output.

```
move	4
@stdout_written	5	moved\n
```

`bin/run-program.sh` starts the JVM with `stdout-per-line.jar` as an agent, built in the image from the runner's `stdout-per-line/` folder.
The folder is a copy of the Java test runner's, with no changes.
Before the program starts, the agent replaces `System.out`, which `io:println` and `io:print` write to, with a stream that sends each print as one event.
It takes the line from the innermost frame of `main.bal` on the stack.
So a print inside a function that a line calls, as in `io:println(greet("you"))`, names the line in the function, and the outer print names the calling line.

- `io:println` and `io:print` each send one event, with all the text the call printed.
- A tab, a new line, a carriage return and a backslash in the text are escaped, so one print is always one line on the pipe.
- Output written to `io:stderr` sends no event.
