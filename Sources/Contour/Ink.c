#include "Contour.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

static int valid(int w, int h, float scale) {
    return w > 0 && h > 0 && w <= 1024 && h <= 1024 &&
           isfinite(scale) && scale > 0 && scale <= 64;
}

PrismInk prism_ink(const uint8_t *p, int w, int h, float scale) {
    PrismInk ink = {0};
    if (!p || !valid(w,h,scale)) return ink;
    int peak = 0;
    for (int i=0; i<w*h; ++i) if (p[4*i+3]>peak) peak = p[4*i+3];
    if (peak < 16) return ink;
    int minX = w, minY = h, maxX = -1, maxY = -1;
    int area = 0, thick = 0, threshold = (peak*3+4)/5;
    int r = (int)ceilf(1.5f*scale);
    for (int y=0; y<h; ++y) for (int x=0; x<w; ++x) {
        int i = 4*(y*w+x)+3;
        if (p[i] < threshold) continue;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
        ++area;
        if (x>=r && x+r<w && y>=r && y+r<h &&
            p[i-4*r]>=threshold && p[i+4*r]>=threshold &&
            p[i-4*w*r]>=threshold && p[i+4*w*r]>=threshold) ++thick;
    }
    if (area == 0) return ink;
    ink = (PrismInk){minX, minY, maxX-minX+1, maxY-minY+1, 0};
    // Crosshairs with numeric labels occupy very little of their rectangle.
    ink.fine = area < 0.26f*ink.width*ink.height
        || (area < 0.32f*ink.width*ink.height && thick < 0.30f*area)
        || (thick < 0.04f*area && area < 0.55f*ink.width*ink.height);
    return ink;
}

// Preserve the middle of a narrow counter (the hole in a digit) or
// inter-stroke gap. Only constrain dilation between two opposing strokes.
static int gap_limit(const uint8_t *p, int stride, int pos, int length, int radius) {
    int left = 1, right = 1;
    while (left <= radius && pos >= left && p[-left*stride] < 128) ++left;
    while (right <= radius && pos+right < length && p[right*stride] < 128) ++right;
    if (left > radius || right > radius || pos < left || pos+right >= length) return 255;
    int separation = abs(left-right);
    if (separation == 0) return 0;
    if (separation == 1) return 64;
    return 255;
}

static int protect_counter(const uint8_t *alpha, int stride, int i, int w, int h, float grow) {
    const uint8_t *pixel = alpha+i*stride;
    int radius = (int)ceilf(grow)+1;
    int across = gap_limit(pixel,stride,i%w,w,radius);
    int down = gap_limit(pixel,stride*w,i/w,h,radius);
    return across < down ? across : down;
}

// Extra weight belongs on the transparent side only. Leave the crosshair
// axis and text interiors alone. Do not close narrow counters between strokes.
int prism_fine_edge(const uint8_t *source, uint8_t *edge, int w, int h, float backing) {
    if (!source || !edge || !valid(w,h,backing)) return 0;
    size_t bytes = 4*(size_t)w*h;
    uint8_t *extra = malloc(bytes);
    if (!extra) return 0;
    memcpy(extra,source,bytes);
    float grow = fminf(1.5f, fmaxf(0.85f,0.6f*backing));
    int ok = prism_contour(extra,w,h,grow,0,backing);
    if (ok) {
        for (int i=0; i<w*h; ++i) {
            int k = 4*i+3;
            if (extra[k] <= edge[k]) continue;
            int limit = protect_counter(source+3,4,i,w,h,grow);
            int weight = extra[k] < limit ? extra[k] : limit;
            if (weight > edge[k]) edge[k] = (uint8_t)weight;
        }
    }
    free(extra);
    return ok;
}

// Only used underneath a visible native pointer. Unlike an empty ring this
// also covers the silhouette, so small timing differences expose no cutout.
int prism_underlay(uint8_t *rgba, int w, int h, float backing, int fine) {
    if (!rgba || !valid(w,h,backing)) return 0;
    int count = w*h;
    uint8_t *alpha = malloc((size_t)count);
    if (!alpha) return 0;
    for (int i=0; i<count; ++i) alpha[i] = rgba[4*i+3];
    float stroke = 1.8f*backing;
    int ok = prism_contour(rgba,w,h,stroke,0,backing);
    if (ok) for (int i=0; i<count; ++i) {
        int k = 4*i+3;
        if (alpha[i] >= 128) rgba[k] = 255;
        else if (alpha[i] > rgba[k] && alpha[i] >= 64) rgba[k] = alpha[i];
        if (fine && alpha[i]<64 && rgba[k]) {
            int limit = protect_counter(alpha,1,i,w,h,stroke);
            if (rgba[k] > limit) rgba[k] = (uint8_t)limit;
        }
    }
    free(alpha);
    return ok;
}

// Reuse the actual outline, including fine strokes, and include the opaque
// interior. Trim the faint system shadow without filling transparent holes.
void prism_fill(const uint8_t *source, uint8_t *edge, int w, int h) {
    if (!source || !edge || !valid(w,h,1)) return;
    int peak = 0;
    for (int i=3; i<4*w*h; i+=4) if (source[i]>peak) peak = source[i];
    if (peak < 16) return;
    for (int i=3; i<4*w*h; i+=4) {
        float x = (source[i]/(float)peak - 0.22f)/0.54f;
        if (x <= 0) continue;
        if (x > 1) x = 1;
        int a = (int)lroundf(255*x*x*(3-2*x));
        if (a > edge[i]) edge[i] = (uint8_t)a;
    }
}
