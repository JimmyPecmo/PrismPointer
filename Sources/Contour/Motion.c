#include "Contour.h"
#include <math.h>

PrismOffset prism_offset(PrismMotion *s, double x, double y, double t,
                         double interval, double lead) {
    const PrismOffset none = {0,0};
    if (!s) return none;
    PrismMotion prev = *s;
    *s = (PrismMotion){x,y,t,0,0,1};
    double dt = t - prev.t;
    if (!prev.seen || !(dt > 0.001 && dt < 0.040) ||
        !(interval > 0 && dt < 1.85*interval) || !(lead > 0)) return none;
    double vx = (x-prev.x)/dt, vy = (y-prev.y)/dt;
    double speed = hypot(vx,vy), old = hypot(prev.vx,prev.vy);
    if (speed < 90 || speed > 6000) return none;
    s->vx = vx;
    s->vy = vy;
    if (old < 90) return none;
    double agreement = (vx*prev.vx + vy*prev.vy)/(speed*old);
    double ratio = fmin(speed,old) / fmax(speed,old);
    if (agreement <= 0.85 || ratio <= 0.50) return none;
    double confidence = fmin(1,(agreement-0.85)/0.1) * fmin(1,(ratio-0.50)/0.35);
    double horizon = fmin(0.012, interval*fmin(lead,1.0));
    double delta = confidence*fmin(horizon, 12.0/speed);
    return (PrismOffset){vx*delta, vy*delta};
}
