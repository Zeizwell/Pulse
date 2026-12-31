"""FTPlayer-style continuous AY masks for Pulse. Run python tools/gen_meandr.py."""
from pathlib import Path

PERIODS = 4096
WIDTH = 20
STRIDE = PERIODS + WIDTH
MIN_HALF = 3
MAX_HALF = 5 * 8
PAGE_SIZE = 16384
OUTPUT = Path(__file__).resolve().parents[1] / "assets" / "meandr.bin"


def envelopes(page: bytearray) -> None:
    # One period, column-major pairs of glyphs. Each half has 36 columns.
    assert 3 * STRIDE <= 0x3100
    for period in range(256):
        # Same horizontal scale as the tone (AY envelope period * 16).
        pixels = 2 * (MIN_HALF + (37 * period * 16 + 2047) // 4095)
        cols = min(8, (pixels + 4) // 8)
        address = 0xF400 + 16 * cols * (cols - 1) // 2
        page[0x3100 + period] = cols * 16
        page[0x3200 + period] = address & 255
        page[0x3300 + period] = address >> 8

    for triangle in (False, True):
        base = 0x3400 + triangle * 1152
        for width in range(8, 65, 8):
            # Walk the longer axis so steep slopes have no holes.
            def line(x0, y0, x1, y1):
                steps = max(abs(x1 - x0), abs(y1 - y0))
                for i in range(steps + 1):
                    x = x0 + ((x1 - x0) * i + steps // 2) // steps
                    y = y0 + ((y1 - y0) * i + steps // 2) // steps
                    x %= width
                    offset = (y // 16) * 576 + (x // 8) * 16 + y % 16
                    page[base + offset] |= 0x80 >> (x % 8)

            if triangle:
                line(0, 0, width // 2, 31)
                line(width // 2, 31, width, 0)
            else:
                line(0, 31, 0, 0)
                line(0, 0, width - 1, 31)
            base += width * 2
        assert base + 576 <= PAGE_SIZE


def generate() -> bytes:
    # Three planes: upper edge, verticals, lower edge. Bit 7 is leftmost.
    page = bytearray(PAGE_SIZE)
    top, mid, bottom = 0, STRIDE, 2 * STRIDE
    x = 0
    last = PERIODS - 1
    fraction = last // 2
    shelf = bottom
    # A 20-byte read at offset 4095 ends at 4114. Continue through the
    # extra guard byte at 4115 without resetting phase or changing pitch.
    end = STRIDE * 8
    while x < end:
        offset = x // 8
        edge = 0x80 >> (x % 8)
        for plane in (top, mid, bottom):
            page[plane + offset] |= edge

        # Half-period in pixels. Carry the remainder to the next edge.
        acc = fraction + (MAX_HALF - MIN_HALF) * min(offset, last)
        extra, fraction = divmod(acc, last)
        step = MIN_HALF + extra
        for pixel in range(x + 1, min(x + step, end)):
            page[shelf + pixel // 8] |= 0x80 >> (pixel % 8)
        shelf = top if shelf == bottom else bottom
        x += step
    envelopes(page)
    return bytes(page)


if __name__ == "__main__":
    OUTPUT.write_bytes(generate())
