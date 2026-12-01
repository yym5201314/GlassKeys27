#import <UIKit/UIKit.h>

#define GKDomain CFSTR("com.glasskeys27.preferences")
#define GKChanged CFSTR("com.glasskeys27.preferences.changed")

typedef struct {
    BOOL enabled;
    CGFloat panelRadius;
    CGFloat opacity;
} GKStyle;

static const GKStyle GKDefault = {YES, 24, .82};

static inline CGFloat GKNumber(CFStringRef key, CGFloat fallback, CGFloat low, CGFloat high) {
    id value = CFBridgingRelease(CFPreferencesCopyAppValue(key, GKDomain));
    if (![value isKindOfClass:NSNumber.class]) return fallback;
    double number = [value doubleValue];
    return isfinite(number) ? MIN(high, MAX(low, number)) : fallback;
}

static inline GKStyle GKRead(void) {
    CFPreferencesAppSynchronize(GKDomain);
    return (GKStyle){GKNumber(CFSTR("Enabled"), GKDefault.enabled, 0, 1) != 0,
        GKNumber(CFSTR("PanelRadius"), GKDefault.panelRadius, 0, 40),
        GKNumber(CFSTR("Opacity"), GKDefault.opacity, 0, 1)};
}

