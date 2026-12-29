import ballerina/io;

function step() {
    move();
    io:println("moved");
}

function greet(string who) returns string {
    io:print("hello ");
    return who;
}

public function main() {
    io:println("Starting");
    step();
    io:print("a\t"); io:println("b\\c");
    io:println(3, " moves");
    io:println(greet("you"));
}
