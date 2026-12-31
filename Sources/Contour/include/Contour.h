#ifndef PRISM_CONTOUR_H
#define PRISM_CONTOUR_H

#include <stdint.h>

// Convert a padded RGBA8 cursor to a black premultiplied RGBA8 layer mask,
// in place. Returns 0 if there is no drawable silhouette or on invalid input.
// width and height include transparent margins and are limited to 1024 each.
int prism_contour(uint8_t *rgba, int width, int height,
                  float strokePixels, float glow, float pixelsPerPoint);

// Split a premultiplied cursor bitmap into its retained body and a mask for
// the existing rim. The two buffers must have 4 * width * height bytes each.
int prism_rim(uint8_t *body, uint8_t *mask, int width, int height, float scale);

// Estimate only a visual offset. No pointer changes or input event handling.
typedef struct {
    double x, y, t, vx, vy;
    int seen;
} PrismMotion;
typedef struct { double x, y; } PrismOffset;
PrismOffset prism_offset(PrismMotion *motion, double x, double y, double time,
                         double interval, double lead);

// The retry clock lives only for the running overlay. The native pointer
// may be restored by the Dock multiple times in one second.
typedef struct {
    double next;
    int failures;
    int edge;
} PrismRecovery;
int prism_should_try(PrismRecovery *clock, double now, int atEdge);
void prism_did_try(PrismRecovery *clock, double now, int success);
// Top-down bounds of the visible ink, excluding padding and soft shadow.
typedef struct { int x, y, width, height, fine; } PrismInk;
PrismInk prism_ink(const uint8_t *rgba, int w, int h, float scale);
int prism_fine_edge(const uint8_t *source, uint8_t *edge, int w, int h, float backing);
int prism_underlay(uint8_t *rgba, int w, int h, float backing, int fine);
void prism_fill(const uint8_t *source, uint8_t *edge, int w, int h);
#endif
