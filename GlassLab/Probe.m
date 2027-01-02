#include <math.h>
#import "Probe.h"
#import <QuartzCore/QuartzCore.h>

// Work only on our own panel's existing material. Never request image data.
NSString *PPAdjust(NSView *view, NSDictionary<NSString *, NSNumber *> *values) {
    if (!view.layer) return @"Waiting for layer";
    NSMutableArray *pending = [NSMutableArray arrayWithObject:view.layer];
    int matched = 0, supported = 0, layers = 0;
    NSString *scale = @"–";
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
                layers++;
                if ([layer isKindOfClass:NSClassFromString(@"CABackdropLayer")] &&
                    [layer respondsToSelector:NSSelectorFromString(@"scale")] &&
                    [layer respondsToSelector:NSSelectorFromString(@"setScale:")]) {
                    @try {
                        NSNumber *v = [layer valueForKey:@"scale"];
                        scale = [NSString stringWithFormat:@"%.2f", v.doubleValue];
                        if (v.doubleValue > 0 && v.doubleValue < 1)
                            [layer setValue:@1.0 forKey:@"scale"];
                    } @catch (NSException *exception) { rejected = YES; }
                }
                NSString *name = [filter respondsToSelector:NSSelectorFromString(@"name")] ?
                    [filter valueForKey:@"name"] : nil;
                for (NSString *key in values) {
                    if (![keys containsObject:key]) continue;
                    @try {
                        // Count only values already present when this tick began.
                        supported++;
                        NSNumber *old = [filter valueForKey:key];
                        if ([old isKindOfClass:NSNumber.class] &&
                            fabs(old.doubleValue - values[key].doubleValue) <= 0.001) {
                            matched++;
                            continue;
                        }
                        [filter setValue:values[key] forKey:key];
                        changed = YES;
                        if (name.length && ![name containsString:@"."]) {
                            NSString *path = [NSString stringWithFormat:@"filters.%@.%@",name,key];
                            [layer setValue:values[key] forKeyPath:path];
                        }
                    } @catch (NSException *exception) { rejected = YES; }
                }
            }
            if (changed) layer.filters = filters;
        }
    } @catch (NSException *exception) { return @"Material unavailable on this OS"; }
    @finally { [CATransaction commit]; }
    if (!found) return @"No adjustable glass filter found";
    return [NSString stringWithFormat:@"Before write  %d/%d  •  Filters %d  •  Scale %@%@",
        matched, supported, layers, scale, rejected ? @"  •  Rejected" : @""];
}
