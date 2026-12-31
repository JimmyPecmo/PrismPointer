#include "Contour.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

static float clamp01(float x) { return fmaxf(0, fminf(1, x)); }

// First compute vertical distances, then evaluate the lower envelope of
// squared distance functions along each row. Both passes are linear in area.
// An alpha cutoff excludes most of the native cursor's translucent shadow.
int prism_contour(uint8_t *rgba, int w, int h, float stroke, float glow, float scale) {
    if (!rgba || w < 1 || w > 1024 || h < 1 || h > 1024 ||
        !isfinite(stroke) || stroke <= 0 || !isfinite(glow) ||
        !isfinite(scale) || scale <= 0) return 0;
    const int count = w * h;
    int peak = 0;
    for (int i = 0; i < count; ++i)
        if (rgba[4*i+3] > peak) peak = rgba[4*i+3];
    if (peak < 16) return 0;
    int cutoff = (peak + 1) / 2;
    int *vertical = malloc((size_t)count * sizeof(int));
    if (!vertical) return 0;
    const int far = 4096;
    for (int x = 0; x < w; ++x) {
        int d = far;
        for (int y = 0; y < h; ++y) {
            int i = y*w+x;
            d = rgba[4*i+3] >= cutoff ? 0 : d+1;
            vertical[i] = d;
        }
        d = far;
        for (int y = h-1; y >= 0; --y) {
            int i = y*w+x;
            d = vertical[i] < d+1 ? vertical[i] : d+1;
            vertical[i] = d >= far ? far*far : d*d;
        }
    }
    memset(rgba, 0, (size_t)count * 4);
    const float sigma = 2.4f * scale;
    const float strength = 0.78f * clamp01(glow);
    int sites[1024];
    float starts[1024];
    for (int y = 0; y < h; ++y) {
        const int *row = vertical + y*w;
        int end = -1;
        for (int x = 0; x < w; ++x) {
            if (row[x] == far*far) continue;
            float split = -INFINITY;
            while (end >= 0) {
                int p = sites[end];
                split = (float)(row[x]+x*x-row[p]-p*p) / (2*(x-p));
                if (split > starts[end]) break;
                --end;
            }
            sites[++end] = x;
            starts[end] = end == 0 ? -INFINITY : split;
        }
        // At least one column contains a foreground pixel, since peak >= 16.
        int k = 0;
        for (int x = 0; x < w; ++x) {
            while (k < end && starts[k+1] <= x) ++k;
            int p = sites[k], dx = x-p;
            int d2 = row[p]+dx*dx;
            if (d2 == 0) continue;  // leave the native pointer untouched
            float outside = sqrtf((float)d2) - stroke;
            float a = clamp01(1.0f - outside);
            if (strength > 0 && outside > 0 && outside < 4*sigma) {
                float z = outside / sigma;
                a += (1-a) * strength * expf(-0.5f*z*z);
            }
            rgba[4*(y*w+x)+3] = (uint8_t)(255*a+0.5f);
        }
    }
    free(vertical);
    return 1;
}
