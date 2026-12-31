#include "Contour.h"

int prism_should_try(PrismRecovery *s, double now, int atEdge) {
    if (s->edge != atEdge) {
        // The cursor entered or left a system UI region. Don't wait for
        // a previous failure there to time out before testing again.
        s->edge = atEdge;
        s->next = 0;
        s->failures = 0;
    }
    return now >= s->next;
}

void prism_did_try(PrismRecovery *s, double now, int success) {
    if (success) {
        s->next = 0;
        s->failures = 0;
        return;
    }
    // First retry on the very next display frame. Limit repeated failed
    // calls to WindowServer without ever latching into the fallback.
    const double delay[] = {0, 0.025, 0.050, 0.100};
    s->next = now + delay[s->failures];
    if (s->failures < 3) ++s->failures;
}
