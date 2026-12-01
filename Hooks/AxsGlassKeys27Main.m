#import "AxsGlassKeys27Style.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <os/log.h>
#import <dlfcn.h>

@interface GKOriginal : NSObject
@property CGFloat radius;
@property(strong) UIColor *background;
@property BOOL opaque;
@property BOOL clips;
@property(copy) CALayerCornerCurve curve;
@property CACornerMask corners;
@property CGFloat borderWidth;
@property(strong) UIColor *borderColor;
@end
@implementation GKOriginal
@end

static GKStyle style;
#import "AxsGlassKeys27KeyRendering.h"
#import "AxsGlassKeys27KeyLabels.h"
static NSHashTable<UIView *> *backdrops;
static char originalKey;
static char tintKey;
static char materialKey;
static char hostKey;
static NSHashTable<UIView *> *hosts;
static NSHashTable<UIView *> *docks;
static char dockBackgroundKey;

@interface AxsGlassKeys27DockBackground : NSObject
@property(strong) UIColor *color;
@property(strong) CAShapeLayer *layer;
@end
@implementation AxsGlassKeys27DockBackground
@end

static void AxsGlassKeys27ApplyDockBackground(UIView *dock) {
    AxsGlassKeys27DockBackground *state = objc_getAssociatedObject(dock, &dockBackgroundKey);
    if (!style.enabled || !dock.window || CGRectIsEmpty(dock.bounds)) {
        if (state) {
            if (!dock.backgroundColor || CGColorGetAlpha(dock.backgroundColor.CGColor) == 0)
                dock.backgroundColor = state.color;
            [state.layer removeFromSuperlayer];
            objc_setAssociatedObject(dock, &dockBackgroundKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return;
    }

    CGRect dockRect = [dock convertRect:dock.bounds toView:dock.window];
    CGFloat top = CGFLOAT_MAX;
    for (UIView *backdrop in backdrops.allObjects) {
        if (backdrop.window != dock.window || backdrop.hidden || backdrop.alpha <= 0 ||
            CGRectIsEmpty(backdrop.bounds)) continue;
        CGRect rect = [backdrop convertRect:backdrop.bounds toView:dock.window];
        if (fabs(CGRectGetMinX(rect) - CGRectGetMinX(dockRect)) > 2 ||
            fabs(CGRectGetWidth(rect) - CGRectGetWidth(dockRect)) > 2 ||
            CGRectGetMinY(rect) < CGRectGetMinY(dockRect) - 2 ||
            CGRectGetMinY(rect) >= CGRectGetMaxY(dockRect)) continue;
        top = MIN(top, CGRectGetMinY(rect));
    }
    if (top == CGFLOAT_MAX) {
        if (state) {
            if (!dock.backgroundColor || CGColorGetAlpha(dock.backgroundColor.CGColor) == 0)
                dock.backgroundColor = state.color;
            [state.layer removeFromSuperlayer];
            objc_setAssociatedObject(dock, &dockBackgroundKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return;
    }

    UIColor *color = dock.backgroundColor;
    if (color && CGColorGetAlpha(color.CGColor) > 0) {
        if (!state) {
            state = [AxsGlassKeys27DockBackground new];
            state.layer = [CAShapeLayer layer];
            [dock.layer insertSublayer:state.layer atIndex:0];
            objc_setAssociatedObject(dock, &dockBackgroundKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        state.color = color;
        dock.backgroundColor = UIColor.clearColor;
    }
    if (!state) return;

    CGPoint localTop = [dock convertPoint:CGPointMake(CGRectGetMinX(dockRect), top) fromView:dock.window];
    CGRect fill = dock.bounds;
    fill.size.height = CGRectGetMaxY(fill) - localTop.y;
    fill.origin.y = localTop.y;
    CGFloat radius = MIN(style.panelRadius, MIN(fill.size.width, fill.size.height) / 2);
    UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:fill
        byRoundingCorners:UIRectCornerTopLeft | UIRectCornerTopRight
        cornerRadii:CGSizeMake(radius, radius)];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    state.layer.frame = dock.bounds;
    state.layer.path = path.CGPath;
    state.layer.fillColor = [state.color resolvedColorWithTraitCollection:dock.traitCollection].CGColor;
    [CATransaction commit];
}

@interface UIView (GKKeyboardHost)
- (UIView *)inputBackdropView;
@end

@interface GKMaterialState : NSObject
@property float opacity;
@end
@implementation GKMaterialState
@end

static void UpdateMaterial(UIView *view, BOOL suppress) {
    GKMaterialState *state = objc_getAssociatedObject(view, &materialKey);
    if (suppress) {
        if (!state) {
            state = [GKMaterialState new];
            state.opacity = view.layer.opacity;
            objc_setAssociatedObject(view, &materialKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        view.layer.opacity = 0;
    } else if (state) {
        view.layer.opacity = state.opacity;
        objc_setAssociatedObject(view, &materialKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

static void UpdateHost(UIView *host) {
    if (style.enabled && [host respondsToSelector:@selector(inputBackdropView)] &&
        ![host inputBackdropView]) return;
    GKOriginal *state = objc_getAssociatedObject(host, &hostKey);
    if (style.enabled) {
        if (!state) {
            state = [GKOriginal new];
            state.background = host.backgroundColor;
            state.opaque = host.opaque;
            objc_setAssociatedObject(host, &hostKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        } else if (host.backgroundColor && CGColorGetAlpha(host.backgroundColor.CGColor) > 0) {
            state.background = host.backgroundColor;
        }
        host.backgroundColor = UIColor.clearColor;
        host.opaque = NO;
    } else if (state) {
        host.backgroundColor = state.background;
        host.opaque = state.opaque;
        objc_setAssociatedObject(host, &hostKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

static void Apply(UIView *view) {
    CALayer *layer = view.layer;
    GKOriginal *original = objc_getAssociatedObject(view, &originalKey);
    CALayer *tint = objc_getAssociatedObject(view, &tintKey);
    {
        Class materialClass = NSClassFromString(@"UIKBBackdropView");
        for (UIView *child in view.subviews) {
            if ((materialClass && [child isKindOfClass:materialClass]) ||
                [child isKindOfClass:UIVisualEffectView.class]) {
                UpdateMaterial(child, style.enabled);
            }
        }
    }
    if (!style.enabled) {
        if (original) {
            layer.cornerRadius = original.radius;
            layer.cornerCurve = original.curve;
            layer.maskedCorners = original.corners;
            layer.masksToBounds = original.clips;
            {
                [tint removeFromSuperlayer];
                objc_setAssociatedObject(view, &tintKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                view.backgroundColor = original.background;
                view.opaque = original.opaque;
                layer.borderWidth = original.borderWidth;
                layer.borderColor = original.borderColor.CGColor;

            }
            objc_setAssociatedObject(view, &originalKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return;
    }

    if (!original) {
        original = [GKOriginal new];
        original.radius = layer.cornerRadius;
        original.curve = layer.cornerCurve;
        original.corners = layer.maskedCorners;
        original.clips = layer.masksToBounds;
        original.background = view.backgroundColor;
        original.opaque = view.opaque;
        original.borderWidth = layer.borderWidth;
        if (layer.borderColor) original.borderColor = [UIColor colorWithCGColor:layer.borderColor];
        objc_setAssociatedObject(view, &originalKey, original, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    CGFloat radius = style.panelRadius;
    layer.cornerRadius = MIN(radius, MIN(view.bounds.size.width, view.bounds.size.height) / 2);
    layer.cornerCurve = kCACornerCurveContinuous;
    layer.maskedCorners = kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    layer.masksToBounds = YES;
    {
        if (view.backgroundColor && CGColorGetAlpha(view.backgroundColor.CGColor) > 0) {
            original.background = view.backgroundColor;
        }
        view.backgroundColor = UIColor.clearColor;
        view.opaque = NO;
        if (!tint) {
            tint = [CALayer layer];
            [layer insertSublayer:tint atIndex:0];
            objc_setAssociatedObject(view, &tintKey, tint, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        tint.frame = view.bounds;
        BOOL dark = view.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
        // Slightly cool light-panel tint, shared by the candidate strip and panel.
        // Keep the dark appearance and the user's opacity unchanged.
        UIColor *panelColor = dark
            ? [UIColor colorWithWhite:.17 alpha:style.opacity]
            : [UIColor colorWithRed:.85 green:.85 blue:.875 alpha:style.opacity];
        tint.backgroundColor = panelColor.CGColor;
        layer.borderWidth = 0.5;
        layer.borderColor = [UIColor colorWithWhite:1 alpha:dark ? .18 : .52].CGColor;
    }
}

static void ObserveClass(NSString *name, SEL selector, BOOL hasArgument, void (^after)(UIView *)) {
    Class cls = NSClassFromString(name);
    if (!cls || ![cls isSubclassOfClass:UIView.class]) return;
    Method method = class_getInstanceMethod(cls, selector);
    if (!method) return;
    if (method_getNumberOfArguments(method) != (hasArgument ? 3u : 2u)) return;
    char type[16];
    method_getReturnType(method, type, sizeof(type));
    if (type[0] != 'v') return;
    if (hasArgument) {
        method_getArgumentType(method, 2, type, sizeof(type));
        if (type[0] != '@') return;
    }
    IMP original = method_getImplementation(method);
    IMP replacement = hasArgument
        ? imp_implementationWithBlock(^(UIView *view, id argument) {
            ((void (*)(UIView *, SEL, id))original)(view, selector, argument);
            after(view);
        })
        : imp_implementationWithBlock(^(UIView *view) {
            ((void (*)(UIView *, SEL))original)(view, selector);
            after(view);
        });
    if (!class_addMethod(cls, selector, replacement, method_getTypeEncoding(method))) {
        method_setImplementation(class_getInstanceMethod(cls, selector), replacement);
    }
}

static void JoinKeyboardBackdrops(void);

static void ApplyVisible(UIView *view) {
    if (!view.window || CGRectIsEmpty(view.bounds)) return;
    [backdrops addObject:view];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    Apply(view);
    if (style.enabled) JoinKeyboardBackdrops();
    [CATransaction commit];
    for (UIView *dock in docks.allObjects) AxsGlassKeys27ApplyDockBackground(dock);
}

static NSHashTable<UIView *> *candidateArrows;
static char candidateBackgroundKey;

static void ApplyCandidateArrow(UIView *arrow) {
    if (CGRectIsEmpty(arrow.bounds)) return;
    UIButton *button = [arrow isKindOfClass:UIButton.class] ? (UIButton *)arrow : nil;
    GKOriginal *original = objc_getAssociatedObject(arrow, &candidateBackgroundKey);
    if (style.enabled) {
        if (!original) {
            original = [GKOriginal new];
            original.background = arrow.backgroundColor;
            original.opaque = arrow.opaque;
            objc_setAssociatedObject(arrow, &candidateBackgroundKey, original, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (CGColorGetAlpha(arrow.backgroundColor.CGColor ?: UIColor.clearColor.CGColor) > 0) {
            original.background = arrow.backgroundColor;
            arrow.backgroundColor = UIColor.clearColor;
        }
        arrow.opaque = NO;
    } else if (original) {
        arrow.backgroundColor = original.background;
        arrow.opaque = original.opaque;
        objc_setAssociatedObject(arrow, &candidateBackgroundKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    for (UIView *child in arrow.subviews) {
        if (child == button.imageView || child == button.titleLabel) continue;
        BOOL background = ([child isKindOfClass:UIVisualEffectView.class] ||
            [child isKindOfClass:UIImageView.class] || child.class == UIView.class) &&
            CGRectContainsRect(CGRectInset(child.frame, -1, -1), arrow.bounds);
        UpdateMaterial(child, style.enabled && background);
    }
}

static NSHashTable<UIView *> *expandedGrids;
static char gridStyleKey;
static void StyleExpandedGrid(UIView *grid) {
    GKOriginal *saved=objc_getAssociatedObject(grid,&gridStyleKey);
    CALayer *layer=grid.layer;
    if (!style.enabled || CGRectGetHeight(grid.bounds) <= 80) {
        if (!saved) return;
        layer.cornerRadius=saved.radius;
        layer.cornerCurve=saved.curve;
        layer.maskedCorners=saved.corners;
        layer.masksToBounds=saved.clips;
        grid.backgroundColor=saved.background;
        objc_setAssociatedObject(grid,&gridStyleKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (!saved) {
        saved=[GKOriginal new];
        saved.radius=layer.cornerRadius;
        saved.curve=layer.cornerCurve;
        saved.corners=layer.maskedCorners;
        saved.clips=layer.masksToBounds;
        saved.background=grid.backgroundColor;
        objc_setAssociatedObject(grid,&gridStyleKey,saved,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    layer.cornerRadius=style.panelRadius;
    layer.cornerCurve=kCACornerCurveContinuous;
    layer.maskedCorners=kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    layer.masksToBounds=YES;
    BOOL dark=grid.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark;
    // Match the panel tint composited onto the chat background. An opaque
    // result keeps the fading blue send key from showing through the grid.
    CGFloat opacity=style.opacity;
    grid.backgroundColor=dark?[UIColor colorWithWhite:.17*opacity alpha:1]:
        [UIColor colorWithRed:1-.15*opacity green:1-.15*opacity blue:1-.125*opacity alpha:1];
}

static char candidateClipKey;
static NSHashTable<UIScrollView *> *candidateLists;

static void ClipCandidateList(UIScrollView *list, UIView *arrow) {
    CAShapeLayer *clip = objc_getAssociatedObject(list, &candidateClipKey);
    CGRect bounds = list.bounds;
    CGRect button = arrow ? [arrow convertRect:arrow.bounds toView:list] : CGRectNull;
    BOOL overlaps = arrow && arrow.window == list.window && !arrow.hidden && arrow.alpha > 0 &&
        CGRectIntersectsRect(bounds, button) && CGRectGetMidX(button) > CGRectGetMidX(bounds);
    if (!style.enabled || !overlaps) {
        if (clip && list.layer.mask == clip) list.layer.mask = nil;
        return;
    }
    if (list.layer.mask && list.layer.mask != clip) return;
    if (!clip) {
        clip = [CAShapeLayer layer];
        objc_setAssociatedObject(list, &candidateClipKey, clip, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    CGRect occluded=CGRectIntersection(bounds,button);
    occluded=CGRectOffset(occluded,-bounds.origin.x,-bounds.origin.y);
    UIBezierPath *visible=[UIBezierPath bezierPathWithRect:(CGRect){CGPointZero,bounds.size}];
    [visible appendPath:[UIBezierPath bezierPathWithRect:occluded]];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    clip.frame = bounds;
    clip.fillRule=kCAFillRuleEvenOdd;
    clip.path=visible.CGPath;
    list.layer.mask = clip;
    [CATransaction commit];
}

static UIView *CandidateArrowForList(UIView *list) {
    for (UIView *parent = list.superview; parent && ![parent isKindOfClass:UIWindow.class];
         parent = parent.superview) {
        for (UIView *arrow in candidateArrows.allObjects) {
            if ([arrow isDescendantOfView:parent] && arrow.window == list.window) return arrow;
        }
    }
    return nil;
}

static void JoinKeyboardBackdrops(void) {
    for (UIView *panel in backdrops.allObjects) {
        if (!panel.window || panel.hidden || panel.alpha <= 0 || panel.bounds.size.height < 100) continue;
        CGRect body = [panel convertRect:panel.bounds toView:panel.window];
        for (UIView *bar in backdrops.allObjects) {
            if (bar == panel || bar.window != panel.window || bar.hidden || bar.alpha <= 0 ||
                bar.bounds.size.height <= 0 || bar.bounds.size.height > 80) continue;
            CGRect top = [bar convertRect:bar.bounds toView:bar.window];
            if (fabs(CGRectGetMaxY(top) - CGRectGetMinY(body)) > 2 ||
                fabs(CGRectGetMinX(top) - CGRectGetMinX(body)) > 2 ||
                fabs(CGRectGetWidth(top) - CGRectGetWidth(body)) > 2) continue;
            panel.layer.cornerRadius = 0;
            panel.layer.borderWidth = 0;
            bar.layer.borderWidth = 0;
            break;
        }
    }
}

static void Reapply(void) {
    for(UIView *view in gkLabelViews.allObjects)GKApplyKeyLabel(view);
    for(UIView *grid in expandedGrids.allObjects)StyleExpandedGrid(grid);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    for (UIView *arrow in candidateArrows.allObjects) ApplyCandidateArrow(arrow);
    for (UIScrollView *list in candidateLists.allObjects) ClipCandidateList(list, CandidateArrowForList(list));
    for (UIView *host in hosts.allObjects) {
        if (!style.enabled || host.window) UpdateHost(host);
    }
    for (UIView *view in backdrops.allObjects) {
        if (!style.enabled || view.window) Apply(view);
    }
    if (style.enabled) JoinKeyboardBackdrops();
    [CATransaction commit];
    for (UIView *dock in docks.allObjects) AxsGlassKeys27ApplyDockBackground(dock);
}

static void Reload(CFNotificationCenterRef center, void *observer, CFStringRef name,
                   const void *object, CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        style = GKRead();
        Reapply();
    });
}

// The portrait QWERTY letter caps are baked into full-plane split images.
static char splitMaskKey;
static void StyleSplitLetters(UIView *plane) {
    CGRect bounds=plane.bounds;
    BOOL match=style.enabled && fabs(bounds.size.width-430)<0.5 && fabs(bounds.size.height-243)<0.5;
    id tree=GKObject(plane,@"keyplane");
    id keys=GKObject(tree,@"keys");
    NSMutableSet *letters=[NSMutableSet set];
    if(match && ([keys isKindOfClass:NSArray.class]||[keys isKindOfClass:NSSet.class])) {
        for(id key in keys){
            id title=GKObject(key,@"displayString");
            if (![title isKindOfClass:NSString.class] || ![title length]) title=GKObject(key,@"representedString");
            if ([title isKindOfClass:NSString.class]) title=[title precomposedStringWithCompatibilityMapping];
            if([title isKindOfClass:NSString.class]&&[title length]==1)[letters addObject:[title lowercaseString]];
        }
    }
    BOOL numeric=match&&[letters containsObject:@"1"]&&[letters containsObject:@"0"]&&[letters containsObject:@"5"]&&[letters containsObject:@"9"];
    match=match&&[letters containsObject:@"q"]&&[letters containsObject:@"z"]&&[letters containsObject:@"m"];
    for(UIView *split in plane.subviews){
        if(![split isKindOfClass:NSClassFromString(@"UIKBSplitImageView")])continue;
        CAShapeLayer *mask=objc_getAssociatedObject(split,&splitMaskKey);
        if(!match&&!numeric){if(mask&&split.layer.mask==mask)split.layer.mask=nil;continue;}
        NSString *layout=numeric?@"numeric":@"letters";
        if (!CGRectEqualToRect(split.bounds,bounds)) {
            if(mask && split.layer.mask==mask)split.layer.mask=nil;
            continue;
        }
        if(split.layer.mask && (split.layer.mask!=mask || [mask.name isEqual:layout]))continue;
        UIBezierPath *path=[UIBezierPath bezierPathWithRect:bounds];
        // Punch out each old cap, then put back its rounded, shadow-free interior.
        int counts[]={10,9,7}; CGFloat starts[]={4,26,69.5};
        if(numeric){counts[1]=10; starts[1]=4; counts[2]=6; starts[2]=61.3;}
        for(int row=0;row<3;row++)for(int col=0;col<counts[row];col++){
            CGRect box=CGRectMake(starts[row]+col*42.7,8+row*56,37,45);
            if(numeric && row==2)box=CGRectMake(starts[row]+col*52.2,120,46.5,45);
            [path appendPath:[UIBezierPath bezierPathWithRect:CGRectInset(box,-2,-2)]];
            [path appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectInset(box,0.7,0.8) cornerRadius:8]];
        }
        mask=[CAShapeLayer layer];mask.name=layout;mask.frame=bounds;mask.path=path.CGPath;mask.fillRule=kCAFillRuleEvenOdd;
        objc_setAssociatedObject(split,&splitMaskKey,mask,OBJC_ASSOCIATION_RETAIN_NONATOMIC);split.layer.mask=mask;
    }
}

__attribute__((constructor)) static void Initialize(void) {
    @autoreleasepool {
        NSOperatingSystemVersion version = NSProcessInfo.processInfo.operatingSystemVersion;
        if (version.majorVersion < 16 || version.majorVersion > 17) return;
        backdrops = [NSHashTable weakObjectsHashTable];
        style = GKRead();
        GKInstallKeyRendering();
        gkLabelViews=[NSHashTable weakObjectsHashTable];
        GKInstallModelFeedback();
        ObserveClass(@"UIKBKeyplaneView",@selector(layoutSubviews),NO,^(UIView *v){StyleSplitLetters(v);});
        ObserveClass(@"UIKeyboardLayoutStar",@selector(layoutSubviews),NO,^(UIView *view){GKSyncActiveKey(view);});
        for(NSString *selector in @[@"layoutSubviews",@"prepareForDisplay",@"didMoveToWindow"]) {
            ObserveClass(@"UIKBKeyView",NSSelectorFromString(selector),NO,^(UIView *view){GKApplyKeyLabel(view);});
        }
        ObserveClass(@"UIKBKeyView",NSSelectorFromString(@"displayLayer:"),YES,^(UIView *view){GKApplyKeyLabel(view);});
        ObserveClass(@"UIKBKeyView",NSSelectorFromString(@"changeBackgroundToActiveIfNecessary"),NO,^(UIView *view){
            GKApplyKeyLabel(view);GKSetLabelPressed(view,YES);
        });
        ObserveClass(@"UIKBKeyView",NSSelectorFromString(@"changeBackgroundToEnabled"),NO,^(UIView *view){
            GKSetLabelPressed(view,NO);GKApplyKeyLabel(view);
        });
        ObserveClass(@"UIKBKeyView",NSSelectorFromString(@"resetRenderedKeyState"),NO,^(UIView *view){
            GKSetLabelPressed(view,NO);GKApplyKeyLabel(view);
        });
        hosts = [NSHashTable weakObjectsHashTable];
        docks = [NSHashTable weakObjectsHashTable];
        candidateArrows = [NSHashTable weakObjectsHashTable];
        candidateLists = [NSHashTable weakObjectsHashTable];
        if (!NSClassFromString(@"TUICandidateArrowButton")) {
            dlopen("/System/Library/PrivateFrameworks/TextInputUI.framework/TextInputUI", RTLD_LAZY | RTLD_LOCAL);
        }
        void (^candidateArrowChanged)(UIView *) = ^(UIView *arrow) {
            if (!arrow.window) return;
            [candidateArrows addObject:arrow];
            ApplyCandidateArrow(arrow);
            for (UIScrollView *list in candidateLists.allObjects) ClipCandidateList(list, CandidateArrowForList(list));
        };
        ObserveClass(@"TUICandidateArrowButton", @selector(layoutSubviews), NO, candidateArrowChanged);
        ObserveClass(@"TUICandidateArrowButton", @selector(didMoveToWindow), NO, candidateArrowChanged);
        ObserveClass(@"TUICandidateArrowButton", @selector(traitCollectionDidChange:), YES, candidateArrowChanged);

        expandedGrids=[NSHashTable weakObjectsHashTable];
        void (^gridChanged)(UIView *)=^(UIView *grid){
            if (!grid.window) return;
            [expandedGrids addObject:grid];
            StyleExpandedGrid(grid);
        };
        ObserveClass(@"TUICandidateGrid",@selector(layoutSubviews),NO,gridChanged);
        ObserveClass(@"TUICandidateGrid",@selector(traitCollectionDidChange:),YES,gridChanged);

        Class scrollClass = UIScrollView.class;
        for (NSString *name in @[@"TUICandidateCollectionView", @"UIKBCandidateCollectionView"]) {
            Class cls = NSClassFromString(name);
            if (![cls isSubclassOfClass:scrollClass]) continue;
            ObserveClass(name, @selector(layoutSubviews), NO, ^(UIView *view) {
                if (!view.window) return;
                [candidateLists addObject:(UIScrollView *)view];
                ClipCandidateList((UIScrollView *)view, CandidateArrowForList(view));
            });
        }

        void (^backdropChanged)(UIView *) = ^(UIView *view) {
            ApplyVisible(view);
        };
        ObserveClass(@"UIKBInputBackdropView", @selector(layoutSubviews), NO, backdropChanged);
        ObserveClass(@"UIKBInputBackdropView", @selector(didMoveToWindow), NO, backdropChanged);
        ObserveClass(@"UIKBInputBackdropView", @selector(traitCollectionDidChange:), YES, backdropChanged);
        ObserveClass(@"UIKBInputBackdropView", NSSelectorFromString(@"_setRenderConfig:"), YES, backdropChanged);
        ObserveClass(@"UIKBBackdropView", @selector(layoutSubviews), NO, ^(UIView *view) {
            UIView *parent = view.superview;
            if ([parent isKindOfClass:NSClassFromString(@"UIKBInputBackdropView")]) {
                ApplyVisible(parent);
            }
        });
        ObserveClass(@"UIKeyboardDockView", @selector(layoutSubviews), NO, ^(UIView *dock) {
            [docks addObject:dock];
            __weak UIView *weakDock = dock;
            dispatch_async(dispatch_get_main_queue(), ^{
                UIView *strongDock = weakDock;
                if (strongDock) AxsGlassKeys27ApplyDockBackground(strongDock);
            });
        });
        ObserveClass(@"UIPeripheralHostView", @selector(layoutSubviews), NO, ^(UIView *host) {
            if (!host.window || ![host respondsToSelector:@selector(inputBackdropView)]) return;
            [hosts addObject:host];
            UpdateHost(host);
            ApplyVisible([host inputBackdropView]);
        });
        if ([NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.tencent.xin"]) {
            void (^remoteHostChanged)(UIView *) = ^(UIView *host) {
                if (!host.window) return;
                [hosts addObject:host];
                UpdateHost(host);
            };
            for (NSString *name in @[@"UIRemoteKeyboardWindow", @"_UIRemoteKeyboardPlaceholderView",
                                     @"_UIRemoteKeyboardInputViewPlaceholder"]) {
                ObserveClass(name, @selector(layoutSubviews), NO, remoteHostChanged);
                ObserveClass(name, @selector(didMoveToWindow), NO, remoteHostChanged);
            }
        }
        [NSNotificationCenter.defaultCenter addObserverForName:UIKeyboardDidShowNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *notification) {
                Reapply();
            }];
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
            NULL, Reload, GKChanged, NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
    }
}
