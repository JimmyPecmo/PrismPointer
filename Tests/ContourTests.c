#include "Contour.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>

static unsigned state = 7;
static unsigned sample(void) {
    state = 1664525u*state + 1013904223u;
    return state >> 16;
}

void check_modes(void);
void check_ink(void);
int main(void) {
    check_modes();
    check_ink();
    uint8_t a[4*31*31] = {0};
    assert(!prism_contour(NULL,1,1,1,0,1));
    assert(!prism_contour(a,1025,1,1,0,1));
    assert(!prism_contour(a,1,1,NAN,0,1));
    assert(!prism_contour(a,31,31,1,0,1));
    int center = 4*(15*31+15)+3;
    a[center] = 255;
    a[center+4] = 60; // shadow
    assert(prism_contour(a,31,31,1,1,1));
    assert(a[center] == 0 && a[center+4] == 255);
    assert(a[center+8] > a[center+12] && a[center+12] > 0);
    assert(a[center-8] == a[center+8] && a[3] == 0);

    // Compare every pixel with a brute-force nearest foreground search.
    for (int t=0; t<300; ++t) {
        int w = 1+sample()%31, h = 1+sample()%31;
        float s = 0.5f + (sample()%40)/4.0f;
        uint8_t source[31*31];
        memset(a, 0, sizeof a);
        for (int i=0; i<w*h; ++i) source[i] = sample()%12 == 0;
        source[sample()%(w*h)] = 1;
        for (int i=0; i<w*h; ++i) a[4*i+3] = source[i]*255;
        assert(prism_contour(a,w,h,s,0,2));
        for (int i=0; i<w*h; ++i) {
            int best = 10000;
            for (int j=0; j<w*h; ++j) if (source[j]) {
                int dx = j%w-i%w, dy = j/w-i/w;
                if (dx*dx+dy*dy < best) best = dx*dx+dy*dy;
            }
            float opacity = best ? fminf(1,fmaxf(0,1+s-sqrtf((float)best))) : 0;
            assert(a[4*i+3] == (uint8_t)(255*opacity+0.5f));
        }
    }
    puts("Contour checks passed (300 reference cases plus bounds, shadow and glow).");
}
