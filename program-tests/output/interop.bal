import ballerina/jballerina.java;
import ballerina/lang.regexp;

final handle interopCalls = checkpanic newFileWriter(getenv(java:fromString("INTEROP_CALLS")));
final handle interopReplies = newBufferedReader(checkpanic newFileReader(getenv(java:fromString("INTEROP_REPLIES"))));

function init() {
    _ = sendInterop("program_started", 0, []);
}

function execInterop(string name, (int|string|boolean)... args) returns string {
    // The nearest frame in main.bal is the student's line that made the call.
    foreach error:StackFrame frame in error("").stackTrace() {
        regexp:Groups? found = re `fileName: main\.bal lineNumber: (\d+)`.findGroups(frame.toString());
        regexp:Span? line = found is regexp:Groups ? found[1] : ();
        if line is regexp:Span {
            return sendInterop(name, checkpanic int:fromString(line.substring()), args);
        }
    }
    return sendInterop(name, 0, args);
}

function sendInterop(string name, int line, (int|string|boolean)[] args) returns string {
    string call = name + "\t" + line.toString();
    foreach int|string|boolean arg in args {
        call += "\t" + arg.toString();
    }
    checkpanic writeInterop(interopCalls, java:fromString(call + "\n"));
    checkpanic flushInterop(interopCalls);

    string reply = java:toString(checkpanic readInterop(interopReplies)) ?: "";
    int? tab = reply.indexOf("\t");
    string status = tab is int ? reply.substring(0, tab) : reply;
    if status != "ok" {
        exitInterop(status == "done" ? 0 : 1);
    }
    return tab is int ? reply.substring(tab + 1) : "";
}

function getenv(handle name) returns handle = @java:Method {'class: "java.lang.System"} external;

function exitInterop(int status) = @java:Method {name: "exit", 'class: "java.lang.System"} external;

function newFileWriter(handle path) returns handle|error = @java:Constructor {
    'class: "java.io.FileWriter",
    paramTypes: ["java.lang.String"]
} external;

function newFileReader(handle path) returns handle|error = @java:Constructor {
    'class: "java.io.FileReader",
    paramTypes: ["java.lang.String"]
} external;

function newBufferedReader(handle reader) returns handle = @java:Constructor {
    'class: "java.io.BufferedReader",
    paramTypes: ["java.io.Reader"]
} external;

function writeInterop(handle writer, handle text) returns error? = @java:Method {
    name: "write",
    'class: "java.io.Writer",
    paramTypes: ["java.lang.String"]
} external;

function flushInterop(handle writer) returns error? = @java:Method {name: "flush", 'class: "java.io.Writer"} external;

function readInterop(handle reader) returns handle|error = @java:Method {name: "readLine", 'class: "java.io.BufferedReader"} external;
