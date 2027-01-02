#include <math.h>
#import "Probe.h"
#import <QuartzCore/QuartzCore.h>

// Work only on our own panel's existing material. Never request image data.
NSString *PPAdjust(NSView *view, NSDictionary<NSString *, NSNumber *> *values) {
    if (!view.layer) return @"Waiting for layer";
    NSMutableArray *pending = [NSMutableArray arrayWithObject:view.layer];
    NSMutableSet *verified = [NSMutableSet set];
    BOOL found = NO, rejected = NO;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    @try {
        while (pending.count) {
            CALayer *layer = pending.lastObject;
            [pending removeLastObject];
            if (layer.sublayers) [pending addObjectsFromArray:layer.sublayers];
            NSArray *filters = layer.filters;
            BOOL changed = NO;
            for (NSObject *filter in filters) {
                if (![filter respondsToSelector:NSSelectorFromString(@"inputKeys")]) continue;
                NSArray *keys = [filter valueForKey:@"inputKeys"];
                if (![keys containsObject:@"inputBlurOpacity0"] &&
                    ![keys containsObject:@"inputInnerRefractionAmount"]) continue;
                found = YES;
                for (NSString *key in values) {
                    if (![keys containsObject:key]) continue;
                    @try {
                        NSNumber *old = [filter valueForKey:key];
                        if (![old isKindOfClass:NSNumber.class] ||
                            fabs(old.doubleValue - values[key].doubleValue) > 0.001) {
                            [filter setValue:values[key] forKey:key];
                            changed = YES;
                        }
                        NSNumber *v = [filter valueForKey:key];
                        if ([v isKindOfClass:NSNumber.class] &&
                            fabs(v.doubleValue - values[key].doubleValue) <= 0.001)
                            [verified addObject:key];
                    } @catch (NSException *exception) { rejected = YES; }
                }
            }
            if (changed) layer.filters = filters;
        }
    } @catch (NSException *exception) { return @"Material unavailable on this OS"; }
    @finally { [CATransaction commit]; }
    if (!found) return @"No adjustable glass filter found";
    int bands = 0;
    for (NSString *k in verified) if ([k hasPrefix:@"inputBlurOpacity"]) bands++;
    return [NSString stringWithFormat:@"Filter readback   •   Blur bands %d/5   •   Radius %@   •   Inner %@   •   Outer %@%@",
            bands, [verified containsObject:@"inputBlurRadius"] ? @"✓" : @"–",
            [verified containsObject:@"inputInnerRefractionAmount"] ? @"✓" : @"–",
            [verified containsObject:@"inputOuterRefractionAmount"] ? @"✓" : @"–",
            rejected ? @"   •   Some settings rejected" : @""];
}
