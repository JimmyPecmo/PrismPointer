#include "Contour.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>

static void two_tone(int scale, int inverted) {
    int n = scale*12;
    uint8_t body[48*48*4] = {0}, mask[48*48*4] = {0};
    for (int y = 2*scale; y < 10*scale; ++y) {
        for (int x = 2*scale; x < 10*scale; ++x) {
            int edge = (x < 3*scale || x >= 9*scale || y < 3*scale || y >= 9*scale);
            uint8_t *p = body+4*(y*n+x);
            p[0] = p[1] = p[2] = (edge != inverted) ? 255 : 0;
            p[3] = 255;
        }
    }
    assert(prism_rim(body,mask,n,n,scale));
    for (int i = 0; i < n*n; ++i) {
        int x = (i%n)/scale, y = (i/n)/scale;
        int inside = x >= 2 && x < 10 && y >= 2 && y < 10;
        int border = inside && (x == 2 || x == 9 || y == 2 || y == 9);
        assert(mask[4*i+3] == 255*border);
        assert(body[4*i+3] == 255*(inside && !border));
        assert(body[4*i] == 0 && body[4*i+1] == 0 && body[4*i+2] == 0);
    }
}

static void varied(void) {
    srand(5);
    uint8_t pixels[32*32*4], orig[32*32*4], mask[32*32*4];
    for (int test = 0; test < 500; ++test) {
        int w = 1 + rand()%32, h = 1 + rand()%32;
        for (int i = 0; i < w*h; ++i) {
            int a = rand()%256;
            pixels[i*4+3] = a;
            for (int j=0; j<3; ++j) pixels[i*4+j] = rand()%(a+1);
        }
        memcpy(orig,pixels,4*w*h);
        PrismInk ink = prism_ink(orig,w,h,2);
        assert(ink.x>=0 && ink.x+ink.width<=w && ink.y>=0 && ink.y+ink.height<=h);
        prism_rim(pixels, mask, w, h, 1 + (test%6)*0.5f);
        for (int i = 0; i < w*h; ++i) {
            int m = mask[4*i+3], b = pixels[4*i+3];
            assert(m <= orig[4*i+3]);
            for (int j=0; j<3; ++j) assert(pixels[4*i+j] <= b);
            double combined = m + b*(1-m/255.0);
            assert(fabs(combined-orig[4*i+3]) <= 0.501);
        }
        prism_fine_edge(orig,mask,w,h,2);
        prism_underlay(pixels,w,h,2,1);
    }
}

static void movement(void) {
    for (int hz=60; hz <= 240; hz *= 2) {
        double dt = 1.0/hz;
        PrismMotion s = {0};
        double step = 600*dt;
        for (int i = 0; i < 15; ++i) {
            PrismOffset p = prism_offset(&s, i*step, 0, dt*i, dt, 0.6);
            assert(p.y == 0);
            if (i < 2) assert(p.x == 0);
            else assert(fabs(p.x-step*0.6) < 0.0001);
        }
        assert(prism_offset(&s, 13*step,0,dt*15,dt,0.6).x == 0); // reversal
        assert(prism_offset(&s, 13*step,0,dt*16,dt,0.6).x == 0); // stop
        assert(prism_offset(&s, 90,0,dt*30,dt,0.6).x == 0); // stale frame
        assert(prism_offset(&s, 100,0,dt*31,dt,0).x == 0); // off
        assert(prism_offset(&s, 2000,0,dt*32,dt,1).x == 0); // warp
    }
    PrismMotion s = {0};
    prism_offset(&s,0,0,0,0.01,1);
    prism_offset(&s,30,30,0.01,0.01,1);
    PrismOffset p = prism_offset(&s,60,60,0.02,0.01,1);
    assert(fabs(hypot(p.x,p.y)-12)<0.0001);
    p = prism_offset(&s,90,30,0.03,0.01,1);
    assert(p.x == 0 && p.y == 0);
}

// A successful re-hide should never accumulate toward a retry limit.
static void dock_recovery(void) {
    for (int hz=60; hz<=240; hz*=2) {
        PrismRecovery state = {0};
        double dt = 1.0/hz, t = 1;
        for (int i=0; i<3*hz; ++i, t+=dt) {
            assert(prism_should_try(&state,t,1));
            prism_did_try(&state,t,1);
            assert(state.failures == 0);
        }
        prism_did_try(&state,t,0);
        t+=dt;
        assert(prism_should_try(&state,t,1));
        int attempts = 0;
        for (int i=0; i<10*hz; ++i, t+=dt) {
            if (!prism_should_try(&state,t,1)) continue;
            ++attempts;
            prism_did_try(&state,t,0);
            assert(state.next-t < 0.101);
        }
        assert(attempts >= 80 && attempts <= 105);
        // Leaving the Dock bypasses any remaining delay.
        assert(prism_should_try(&state,t,0));
        prism_did_try(&state,t,1);
        assert(prism_should_try(&state,t+dt,0) && state.failures == 0);
        // The retry must also succeed without moving off the Dock.
        for (int i=0; i<4; ++i) {
            assert(prism_should_try(&state,t,1));
            prism_did_try(&state,t,0);
            t = state.next;
        }
        assert(prism_should_try(&state,t,1));
        prism_did_try(&state,t,1);
        assert(state.failures == 0 && state.next == 0);
    }
    puts("Dock retry checks passed at 60/120/240 Hz.");
}

void check_modes(void) {
    dock_recovery();
    uint8_t body[16] = {0}, mask[16] = {0};
    assert(!prism_rim(body,mask,2,2,1));
    assert(!prism_rim(body,mask,0,2,1));
    assert(!prism_rim(body,mask,2,2,NAN));
    for (int scale = 1; scale <= 4; ++scale) {
        two_tone(scale,0);
        two_tone(scale,1);
    }
    varied();
    movement();
    puts("Rim and motion checks passed (8 contrast cases, 500 alpha cases, 60/120/240 Hz).");
}
