function move() {
    _ = execInterop("move");
}

function turnLeft() {
    _ = execInterop("turn_left");
}

function canMove() returns boolean {
    return execInterop("can_move") == "true";
}
