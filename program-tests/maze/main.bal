import ballerina/io;

public function main() {
    move();
    turnLeft();
    if canMove() {
        move();
    }
    io:println("Finished");
}
