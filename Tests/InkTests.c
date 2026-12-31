#include "Contour.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>

enum { N = 88 };
#define INDEX(x,y) (4*((y)*N+(x)))
static void pixel(uint8_t *p, int x, int y, int white) {
    uint8_t *q = p + INDEX(x,y);
    q[0] = q[1] = q[2] = white ? 255 : 0;
    q[3] = 255;
}

// Insets and internal seams reproduce the detector failure without requiring
// a particular macOS cursor pack. Exercise both black-on-white and its inverse.
static void seams(int inverse) {
    uint8_t p[4*N*N] = {0}, mask[4*N*N];
    for (int y=8; y<56; y++) for (int x=9; x<49; x++) {
        int edge = y<10 || y>=54 || x<11 || x>=47;
        int mark = ((x==19 || x==26 || x==33) && y>14 && y<36);
        pixel(p,x,y,(edge || mark) != inverse);
    }
    p[INDEX(73,76)+3] = 46;  // shadow outside solid bounds
    PrismInk ink = prism_ink(p,N,N,2);
    assert(ink.x==9 && ink.y==8 && ink.width==40 && ink.height==48 && !ink.fine);
    uint8_t orig[sizeof p];
    memcpy(orig,p,sizeof p);
    assert(prism_rim(p,mask,N,N,2));
    for(int y=8; y<56; y++) for (int x=9; x<49; x++) {
        int i = INDEX(x,y);
        assert(p[i]==0 && p[i+1]==0 && p[i+2]==0);
        assert(mask[i+3] == (inverse ? 255-orig[i] : orig[i]));
        assert(mask[i+3]+p[i+3] == 255);
    }
    prism_fill(orig,mask,N,N);
    for(int y=8; y<56; y++) for(int x=9; x<49; x++)
        assert(mask[INDEX(x,y)+3]==255);
    assert(mask[INDEX(73,76)+3]==0);
    assert(prism_underlay(orig,N,N,2,0));
    assert(orig[INDEX(24,30)+3]==255); // interior backing
    assert(orig[INDEX(6,20)+3]==255);  // three full pixels, then antialiasing
    assert(orig[INDEX(5,20)+3]>0 && orig[INDEX(4,20)+3]==0);
    assert(orig[INDEX(73,76)+3]==0);
}

static void fine_pointer(void) {
    uint8_t p[4*N*N] = {0}, body[4*N*N], mask[4*N*N];
    for (int k=6; k<60; k++) for (int j=-2; j<=2; ++j) {
        pixel(p,31+j,k,abs(j)==2);
        pixel(p,k,31+j,abs(j)==2);
    }
    for (int y=48; y<68; ++y) for (int x=51; x<65; ++x) {
        if (x==51 || y==48 || x==64 || y==67) pixel(p,x,y,1);
    }
    // Two opposing digit strokes with a 1 px counter.
    for (int y=52; y<60; ++y) {
        pixel(p,72,y,1);
        pixel(p,74,y,1);
    }
    PrismInk ink = prism_ink(p,N,N,2);
    assert(ink.fine && ink.x==6 && ink.y==6 && ink.width==69 && ink.height==62);
    memcpy(body,p,sizeof p);
    assert(prism_rim(body,mask,N,N,2));
    assert(prism_fine_edge(p,mask,N,N,2));
    assert(mask[INDEX(28,16)+3]==255);
    assert(mask[INDEX(31,16)+3]==0);
    assert(mask[INDEX(73,54)+3]==0);
    assert(mask[INDEX(56,55)+3]==0);
    prism_fill(p,mask,N,N);
    assert(mask[INDEX(31,16)+3]==255 && mask[INDEX(28,16)+3]==255);
    assert(mask[INDEX(73,54)+3]==0 && mask[INDEX(56,55)+3]==0);
    assert(prism_underlay(p,N,N,2,1));
    assert(p[INDEX(31,16)+3]==255 && p[INDEX(27,16)+3]==255);
    assert(p[INDEX(73,54)+3]==0 && p[INDEX(56,55)+3]==0);
}

void check_ink(void) {
    seams(0);
    seams(1);
    fine_pointer();
    puts("Ink checks passed for padding, inner strokes, dark fills, fine details and fallback.");
}
