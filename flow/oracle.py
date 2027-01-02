# SPDX-License-Identifier: MIT

import argparse
import csv
import json
import random
from pathlib import Path

MIN32, MAX32 = -(1 << 31), (1 << 31) - 1
SUITES = (
    "zero", "impulse-pos", "impulse-neg",
    "step-pos", "step-neg", "random",
)


def check_coefficients():
    spec = json.loads(Path(__file__).with_name("benchmark.json").read_text())
    parameters = (
        spec["taps"],
        spec["input_bits"],
        spec["coefficient_scale"],
        spec["coefficient_factor"],
        spec["output_shift"],
    )
    if parameters != (31, 32, 65536, 16, 12):
        raise ValueError("The frozen benchmark parameters have changed")

    half = spec["coefficients_half"]
    if len(half) != 16 or any(type(c) is not int for c in half):
        raise ValueError("Expected 16 integer coefficients including the center")

    # Mirror the first 15 taps without repeating the center.
    coefficients = half + half[-2::-1]
    if len(coefficients) != spec["taps"]:
        raise ValueError("Expected 31 coefficients")
    if coefficients != coefficients[::-1]:
        raise ValueError("The coefficients are not symmetric")
    if any(c % 16 for c in coefficients):
        raise ValueError("The coefficient reduction is not exact")

    # Keep validation active even when Python uses -O.
    reduced = tuple(c // 16 for c in coefficients)
    if any(not -(1 << 12) <= d < (1 << 12) for d in reduced):
        raise ValueError("A reduced coefficient exceeds signed 13 bits")
    if sum(reduced) != 4085:
        raise ValueError("Unexpected sum of reduced coefficients")
    if sum(abs(d) for d in reduced) != 6901:
        raise ValueError("Unexpected sum of absolute reduced coefficients")
    return reduced


# Check the benchmark before any caller can use the reference model.
D = check_coefficients()


def print_coefficient_report():
    print("Taps:", len(D))
    print("Reduced center coefficient:", D[15])
    print("Sum of reduced coefficients:", sum(D))
    print("Sum of absolute reduced coefficients:", sum(map(abs, D)))
    print("Frozen coefficient checks: PASS")


def output_y(a):
    # Round negative sums down, then saturate the final output.
    return max(MIN32, min(MAX32, a // (1 << 12)))


def fir(samples):
    # Start each stream with zero history.
    history = [0] * len(D)
    for x in samples:
        if type(x) is not int or not MIN32 <= x <= MAX32:
            raise ValueError("Input must be a signed 32-bit integer")

        # Tap 0 multiplies the newest sample.
        history[1:] = history[:-1]
        history[0] = x
        a = sum(d * value for d, value in zip(D, history))

        # Keep the exact signed 45-bit sum without intermediate truncation.
        if not -(1 << 44) <= a < (1 << 44):
            raise OverflowError("Accumulator exceeds signed 45 bits")
        yield a, output_y(a)


def smoke_check():
    if list(fir([1])) != [(-8, -1)]:
        raise RuntimeError("The initial oracle smoke check failed")
    print("X=1: A=-8, y=-1")
    print("Initial oracle smoke check: PASS")


def write_stimulus(suite, out_dir):
    if suite == "random":
        # Keep the seed and draw sequence local to this input stream.
        rng = random.Random(1)
        samples = [rng.randint(MIN32, MAX32) for _ in range(4096)]
    elif suite == "zero":
        samples = [0] * 64
    else:
        amplitude = MIN32 if suite.endswith("neg") else MAX32
        if suite.startswith("impulse"):
            samples = [amplitude] + [0] * 63
        else:
            samples = [amplitude] * 64

    out_dir.mkdir(parents=True, exist_ok=True)
    output = out_dir / f"{suite}.csv"
    # Fix the encoding and line endings for byte-for-byte comparisons.
    with output.open("w", encoding="utf-8", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(("index", "x", "gap_periods", "gap", "a", "y"))
        # Each file starts with zero history and has no extra input gaps.
        for index, (x, (a, y)) in enumerate(zip(samples, fir(samples), strict=True)):
            writer.writerow((index, x, 0, 0, a, y))
    print(f"{suite}: {len(samples)} samples")


def main():
    parser = argparse.ArgumentParser()
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--check-coefficients", action="store_true")
    mode.add_argument("--smoke", action="store_true")
    mode.add_argument("--suite", choices=SUITES)
    parser.add_argument(
        "--out-dir", type=Path,
        default=Path(__file__).resolve().parents[1] / "results" / "stim",
    )
    args = parser.parse_args()

    if args.check_coefficients:
        print_coefficient_report()
    elif args.smoke:
        smoke_check()
    else:
        write_stimulus(args.suite, args.out_dir)


if __name__ == "__main__":
    main()
