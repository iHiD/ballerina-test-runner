function inner(int[] xs) returns int {
    return xs[5];
}

function outerFn() returns int {
    return inner([1, 2]);
}

public function main() {
    move();
    int x = outerFn();
    move();
}
