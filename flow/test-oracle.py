# SPDX-License-Identifier: MIT

import unittest

from oracle import D, fir, output_y

MIN32, MAX32 = -(1 << 31), (1 << 31) - 1

# Use a separate fixed sequence rather than the model's coefficient data.
EXPECTED_D = (
    -8, -8, 16, 15, -33, -26, 63, 38,
    -113, -50, 203, 61, -398, -68, 1291, 2119,
    1291, -68, -398, 61, 203, -50, -113, 38,
    63, -26, -33, 15, 16, -8, -8,
)


class OracleTests(unittest.TestCase):
    def test_coefficients(self):
        self.assertEqual(D, EXPECTED_D)

    def test_floor(self):
        # Negative fractions must round down, not toward zero.
        cases = (
            (-4097, -2), (-4096, -1), (-1, -1),
            (0, 0), (4095, 0), (4096, 1),
        )
        for a, expected in cases:
            with self.subTest(a=a):
                self.assertEqual(output_y(a), expected)
        self.assertEqual(list(fir([1])), [(-8, -1)])

    def test_saturation(self):
        cases = (
            (MAX32 * 4096 - 1, MAX32 - 1),
            (MAX32 * 4096, MAX32),
            ((MAX32 + 1) * 4096, MAX32),
            (MIN32 * 4096 - 1, MIN32),
            (MIN32 * 4096, MIN32),
            ((MIN32 + 1) * 4096, MIN32 + 1),
        )
        for a, expected in cases:
            with self.subTest(a=a):
                self.assertEqual(output_y(a), expected)

    def test_zero(self):
        self.assertEqual(list(fir([])), [])
        self.assertEqual(list(fir([0] * 64)), [(0, 0)] * 64)

    def test_impulse(self):
        # A magnitude of 4096 makes each output equal to a signed tap.
        for amplitude, sign in ((4096, 1), (-4096, -1)):
            with self.subTest(amplitude=amplitude):
                expected = [(d * amplitude, sign * d) for d in EXPECTED_D]
                expected += [(0, 0)] * 33
                actual = list(fir([amplitude] + [0] * 63))
                self.assertEqual(actual, expected)

    def test_step(self):
        cases = (
            (MAX32, 2141716479, MAX32),
            (MIN32, -2141716480, MIN32),
        )
        for amplitude, settled_y, peak_y in cases:
            with self.subTest(amplitude=amplitude):
                actual = list(fir([amplitude] * 64))
                # The prefix through tap 16 sums to 4393 and must saturate.
                self.assertEqual(actual[16], (4393 * amplitude, peak_y))
                # All 31 taps sum to 4085 once the history is full.
                self.assertEqual(
                    actual[30:], [(4085 * amplitude, settled_y)] * 34
                )

    def test_extremes(self):
        # Reverse the tap order to build the chronological input window.
        maximum = [MAX32 if d > 0 else MIN32 for d in reversed(EXPECTED_D)]
        minimum = [MIN32 if d > 0 else MAX32 for d in reversed(EXPECTED_D)]
        # Positive taps sum to 5493; negative taps sum to -1408.
        self.assertEqual(list(fir(maximum))[-1], (14819784649355, MAX32))
        self.assertEqual(list(fir(minimum))[-1], (-14819784653440, MIN32))

    def test_input_range(self):
        for x in (MIN32 - 1, MAX32 + 1, True, 1.0):
            with self.subTest(x=x):
                with self.assertRaises(ValueError):
                    list(fir([x]))


if __name__ == "__main__":
    unittest.main()
