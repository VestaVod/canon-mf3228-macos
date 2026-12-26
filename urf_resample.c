/* Fast nearest-neighbour 1-bit bitmap resampler for Canon MF3228 URF filter.
 * Usage: urf_resample <src_w> <src_h> <packed_bitmap_file>
 * Reads src_h rows of (src_w+7)/8 bytes, writes 6768 rows of 590 bytes (A4 600dpi).
 * SPDX-License-Identifier: GPL-3.0-only
 */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>

#define TARGET_W 4720
#define TARGET_H 6768
#define TARGET_ROW (TARGET_W / 8)

static inline int get_bit(const uint8_t *row, int x) {
    return (row[x >> 3] >> (7 - (x & 7))) & 1;
}

int main(int argc, char **argv) {
    if (argc != 4) {
        fprintf(stderr, "Usage: urf_resample <src_w> <src_h> <file>\n");
        return 1;
    }
    int src_w = atoi(argv[1]), src_h = atoi(argv[2]);
    if (src_w <= 0 || src_h <= 0) return 1;
    int src_row = (src_w + 7) / 8;
    FILE *f = fopen(argv[3], "rb");
    if (!f) { perror("fopen"); return 1; }
    uint8_t *src = malloc((size_t)src_row * src_h);
    if (!src) return 1;
    if (fread(src, 1, (size_t)src_row * src_h, f) != (size_t)src_row * src_h) {
        fprintf(stderr, "short read\n"); free(src); fclose(f); return 1;
    }
    fclose(f);

    int *xmap = malloc(TARGET_W * sizeof(int));
    for (int x = 0; x < TARGET_W; x++) {
        int sx = (x * src_w) / TARGET_W;
        xmap[x] = sx < src_w ? sx : src_w - 1;
    }

    uint8_t out[TARGET_ROW];
    for (int y = 0; y < TARGET_H; y++) {
        int sy = (y * src_h) / TARGET_H;
        if (sy >= src_h) sy = src_h - 1;
        const uint8_t *srow = src + (size_t)sy * src_row;
        for (int i = 0; i < TARGET_ROW; i++) out[i] = 0;
        for (int x = 0; x < TARGET_W; x++) {
            if (get_bit(srow, xmap[x])) out[x >> 3] |= 1 << (7 - (x & 7));
        }
        fwrite(out, 1, TARGET_ROW, stdout);
    }
    free(xmap); free(src);
    return 0;
}
