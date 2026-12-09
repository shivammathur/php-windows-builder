--TEST--
Operator module globals and arithmetic work through startup and shutdown
--EXTENSIONS--
operator
--FILE--
<?php
class SmokeNumber {
    public function __construct(public int $value) {}
    public function __add($other) { return $this->value + $other; }
    public function __mul($other) { return $this->value * $other; }
}
$a = new SmokeNumber(6);
if ($a + 2 !== 8 || $a * 7 !== 42) throw new Exception('Operator arithmetic failed');
if (1 + 2 !== 3) throw new Exception('Native arithmetic failed');
echo "OK\n";
?>
--EXPECT--
OK
