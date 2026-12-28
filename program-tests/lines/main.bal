function walk(int count) returns int {
    int moved = 0;
    foreach int i in 0 ..< count {
        move();
        moved += 1;
    }
    return moved;
}

public function main() {
    int total = walk(2);
    string name = "maze";
    int[] steps = [1, 2];
    steps.push(3);
    turnLeft(); turnLeft();
    if canMove() {
        move();
    }
}
