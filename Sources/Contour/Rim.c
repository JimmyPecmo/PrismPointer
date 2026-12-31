#include "Contour.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

static int minimum(int a, int b) { return a < b ? a : b; }
static float unit(float x) { return fmaxf(0, fminf(1, x)); }

// Group unpremultiplied RGB samples by their upper four bits per channel.
static int bucket(const uint8_t *p) {
    int n = 0;
    for (int j = 0; j < 3; ++j)
        n = 16*n + minimum(15, (p[j]*255/p[3]) >> 4);
    return n;
}

static int dominant(const int *histogram) {
    int winner = 0;
    for (int i = 1; i < 4096; ++i)
        if (histogram[i] > histogram[winner]) winner = i;
    return winner;
}

static float component(int bin, int j) {
    return (float)((bin >> (8-4*j)) & 15) / 15;
}

int prism_rim(uint8_t *body, uint8_t *mask, int w, int h, float scale) {
    if (!body || !mask || body == mask || w <= 0 || h <= 0 || w > 1024 || h > 1024 ||
        !isfinite(scale) || scale <= 0 || scale > 64) return 0;
    int n = w*h, peak = 0;
    memset(mask, 0, 4*(size_t)n);
    for (int i = 0; i < n; ++i) if (body[4*i+3] > peak) peak = body[4*i+3];
    if (peak < 16) return 0;

    // Inward chamfer distance in thirds of a pixel. A soft drop shadow
    // does not count as a solid part of the cursor.
    int *d = malloc((size_t)n * sizeof(*d));
    if (!d) return 0;
    for (int i = 0; i < n; ++i) {
        if (body[4*i+3] < 0.55f*peak) d[i] = 0;
        else if (i < w || i%w == 0 || i%w == w-1 || i >= n-w) d[i] = 3;
        else d[i] = minimum(minimum(d[i-1],d[i-w])+3, minimum(d[i-w-1],d[i-w+1])+4);
    }
    for (int i = n-w-1; i >= w; --i) {
        if (i%w == 0 || i%w == w-1) continue;
        d[i] = minimum(d[i],minimum(minimum(d[i+1],d[i+w])+3,
                                    minimum(d[i+w-1],d[i+w+1])+4));
    }

    int edge[4096] = {0}, core[4096] = {0};
    float width = fmaxf(scale, 1);
    for (int i = 0; i < n; ++i) {
        const uint8_t *p = body+4*i;
        if (p[3] < 0.78f*peak) continue;
        int bin = bucket(p);
        if (d[i] <= 3*width) ++edge[bin];
        if (d[i] > 3*width) ++core[bin];
    }
    int out = dominant(edge), in = dominant(core);
    float fill[3], axis[3], contrast = 0;
    for (int j = 0; j < 3; ++j) {
        fill[j] = component(in,j);
        axis[j] = component(out,j) - fill[j];
        contrast += axis[j]*axis[j];
    }
    int distinct = edge[out] && core[in] && contrast > 0.09f;
    int painted = 0;
    // Template cursors can have opposite polarities. In particular the
    // pointing, open and closed hands have black ink over white interiors.
    // Use the original pixels for classification but give neutral bodies a
    // common black fill. Do not overwrite colored drag badges or custom art.
    int neutral = 1;
    for (int j = 0; j < 3; ++j) {
        if (fabsf(component(out,j)-component(out,0)) > 0.14f ||
            fabsf(component(in,j)-component(in,0)) > 0.14f) neutral = 0;
    }
    for (int i = 0; i < n; ++i) {
        uint8_t *p = body+4*i;
        if (!p[3]) continue;
        int low = minimum(p[0],minimum(p[1],p[2]));
        int high = (int)fmaxf(p[0], fmaxf(p[1],p[2]));
        int templatePixel = neutral && high-low <= p[3]*0.15f;
        // Keep interior detail, even far from the silhouette. The fingers
        // and the inner corners of four-way arrows are separate pen strokes.
        if (!templatePixel && d[i] > 3*(2*width+1)) continue;
        float a = p[3]/255.0f;
        float fraction;
        if (distinct) {
            // A black arrow and a white hand have opposite foreground
            // colors. Infer both from the image instead of assuming white.
            if (!d[i]) {
                if (p[3] < 0.12f*peak) continue;
                // Only an antialiased edge sample touching the silhouette
                // may take color. Leave detached shadow pixels untouched.
                if (!(i >= w && d[i-w]) && !(i < n-w && d[i+w]) &&
                    !(i%w && d[i-1]) && !(i%w != w-1 && d[i+1])) continue;
            }
            float projection = 0, residual = 0;
            for (int j = 0; j < 3; ++j)
                projection += ((float)p[j]/p[3]-fill[j])*axis[j];
            fraction = unit(projection/contrast);
            for (int j = 0; j < 3; ++j) {
                float error = (float)p[j]/p[3] - fill[j] - fraction*axis[j];
                residual += error*error;
            }
            fraction *= unit(1 - 4*residual);
            if (!d[i]) fraction *= unit((float)p[3]/peak * 2);
        } else {
            // Single-color and very narrow cursors have no separable rim.
            if (!d[i]) continue;
            fraction = unit(width + 1 - d[i]/3.0f);
            if (templatePixel && core[in]) {
                float intensity = (p[0]+p[1]+p[2])/(3.0f*p[3]);
                fraction = fmaxf(fraction, unit((fabsf(intensity-fill[0])-0.1f)/0.8f));
            }
        }
        int m = (int)lroundf(fraction*p[3]);
        if (!m) {
            if (templatePixel && d[i]) p[0] = p[1] = p[2] = 0;
            continue;
        }
        ++painted;
        mask[4*i+3] = (uint8_t)m;
        // Gradient over body must give the original alpha. Remove the
        // old rim color as well, to avoid a white fringe at partial coverage.
        float weight = m/255.0f;
        float left = m == 255 ? 0 : (a-weight)/(1-weight);
        for (int j = 0; j < 3; ++j) {
            float value = p[j]/255.0f;
            if (distinct && a > weight)
                value = (value - weight*component(out,j))/(a-weight);
            else value /= a;
            p[j] = templatePixel ? 0 : (uint8_t)lroundf(255*left*unit(value));
        }
        p[3] = (uint8_t)lroundf(255*left);
    }
    // If color separation found no usable edge, try a narrow geometric
    // outline on the real image before giving up cursor replacement.
    if (!painted) {
        for (int i = 0; i < n; ++i) {
            if (d[i] <= 0 || d[i] > width*3 || !body[4*i+3]) continue;
            mask[4*i+3] = body[4*i+3];
            memset(body+4*i, 0, 4);
            ++painted;
        }
    }
    free(d);
    return painted > 0;
}
