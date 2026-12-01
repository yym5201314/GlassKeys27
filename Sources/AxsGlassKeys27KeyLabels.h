// Presentation only. The overlay never receives touches or accessibility focus.
static char gkLabelOverlayKey,gkHiddenLayerKey,gkPressShadeKey,gkPressStateKey,gkModelPressKey;
static NSHashTable<UIView *> *gkLabelViews;
static void GKShowFeedback(UIView *shade, BOOL pressed) {
    if (!shade || pressed == (shade.tag == 1)) return;
    shade.tag = pressed ? 1 : 0;
    if (pressed) {
        [shade.layer removeAllAnimations];
        shade.alpha = 1;
    } else {
        [UIView animateWithDuration:0.12 delay:0.08 options:UIViewAnimationOptionBeginFromCurrentState
            animations:^{ shade.alpha = 0; } completion:nil];
    }
}
static void GKSetLabelPressed(UIView *keyView, BOOL pressed) {
    objc_setAssociatedObject(keyView,&gkPressStateKey,@(pressed),OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIView *overlay=objc_getAssociatedObject(keyView,&gkLabelOverlayKey);
    UIView *shade=objc_getAssociatedObject(overlay,&gkPressShadeKey);
    GKShowFeedback(shade,pressed||[objc_getAssociatedObject(keyView,&gkModelPressKey) boolValue]);
}
static void GKApplyKeyLabel(UIView *view) {
    if(!NSThread.isMainThread)return;
    UIView *overlay=objc_getAssociatedObject(view,&gkLabelOverlayKey);
    id key=GKObject(view,@"key");
    NSString *title=GKObject(key,@"displayString");
    BOOL space=[title isEqual:@"空格"],send=[title isEqual:@"发送"];
    BOOL active=style.enabled&&(space||send)&&view.window&&view.bounds.size.width>40;
    if(!active) {
        objc_setAssociatedObject(view,&gkModelPressKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        GKSetLabelPressed(view,NO);
        [overlay removeFromSuperview];
        objc_setAssociatedObject(view,&gkLabelOverlayKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        for(CALayer *layer in view.layer.sublayers) {
            NSNumber *saved=objc_getAssociatedObject(layer,&gkHiddenLayerKey);
            if(saved){layer.opacity=saved.floatValue;objc_setAssociatedObject(layer,&gkHiddenLayerKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);}
        }
        return;
    }
    if(!overlay) {
        overlay=[UIView new];overlay.userInteractionEnabled=NO;overlay.accessibilityElementsHidden=YES;
        overlay.layer.cornerRadius=9;overlay.layer.cornerCurve=kCACornerCurveContinuous;
        UILabel *label=[UILabel new];label.tag=2734;label.userInteractionEnabled=NO;
        [overlay addSubview:label];[view addSubview:overlay];
        objc_setAssociatedObject(view,&gkLabelOverlayKey,overlay,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [gkLabelViews addObject:view];
        UIView *shade=[UIView new];shade.userInteractionEnabled=NO;shade.alpha=0;
        shade.backgroundColor=[UIColor colorWithWhite:0 alpha:0.48];
        shade.layer.cornerRadius=9;shade.layer.cornerCurve=kCACornerCurveContinuous;
        [overlay addSubview:shade];
        objc_setAssociatedObject(overlay,&gkPressShadeKey,shade,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    UIEdgeInsets insets=UIEdgeInsetsMake(2,2,2,2);
    SEL insetSel=NSSelectorFromString(@"displayInsets");
    if(GKSignature(object_getClass(view),insetSel,@encode(UIEdgeInsets),@[])) {
        UIEdgeInsets candidate=((UIEdgeInsets(*)(id,SEL))objc_msgSend)(view,insetSel);
        if(candidate.top>=0&&candidate.left>=0&&candidate.bottom>=0&&candidate.right>=0&&candidate.top+candidate.bottom<view.bounds.size.height/2&&candidate.left+candidate.right<view.bounds.size.width/2)insets=candidate;
    }
    [CATransaction begin];[CATransaction setDisableActions:YES];
    insets.left=MAX(2,insets.left);insets.right=MAX(2,insets.right);
    insets.top=MAX(2,insets.top);insets.bottom=MAX(2,insets.bottom);
    overlay.frame=UIEdgeInsetsInsetRect(view.bounds,insets);
    for(CALayer *layer in view.layer.sublayers) {
        if(layer==overlay.layer)continue;
        if(!objc_getAssociatedObject(layer,&gkHiddenLayerKey))objc_setAssociatedObject(layer,&gkHiddenLayerKey,@(layer.opacity),OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        layer.opacity=0;
    }
    BOOL dark=view.traitCollection.userInterfaceStyle==UIUserInterfaceStyleDark;
    BOOL disabled=GKBool(key,@"disabled");
    overlay.backgroundColor=space?(dark?[UIColor colorWithWhite:0.30 alpha:1]:UIColor.whiteColor):(disabled?(dark?[UIColor colorWithWhite:0.22 alpha:1]:[UIColor colorWithRed:.76 green:.76 blue:.78 alpha:1]):UIColor.systemBlueColor);
    UILabel *label=[overlay viewWithTag:2734];label.text=space?@"拼":@"↑";
    label.font=[UIFont systemFontOfSize:space?13:26 weight:space?UIFontWeightRegular:UIFontWeightSemibold];
    label.textAlignment=space?NSTextAlignmentRight:NSTextAlignmentCenter;
    label.textColor=space?[UIColor colorWithWhite:dark?.7:.72 alpha:1]:(disabled?[UIColor colorWithWhite:dark?.5:.65 alpha:1]:UIColor.whiteColor);
    label.frame=space?CGRectMake(4,MAX(0,overlay.bounds.size.height-20),MAX(0,overlay.bounds.size.width-10),17):overlay.bounds;
    UIView *shade=objc_getAssociatedObject(overlay,&gkPressShadeKey);
    shade.frame=overlay.bounds;
    GKShowFeedback(shade,[objc_getAssociatedObject(view,&gkPressStateKey) boolValue]||[objc_getAssociatedObject(view,&gkModelPressKey) boolValue]);
    [view bringSubviewToFront:overlay];[CATransaction commit];
}

static void GKSyncActiveKey(UIView *layout) {
    if(!NSThread.isMainThread)return;
    id active=GKObject(layout,@"activeKey");
    for(UIView *view in gkLabelViews.allObjects) {
        if(![view isDescendantOfView:layout])continue;
        BOOL pressed=style.enabled&&active&&GKObject(view,@"key")==active;
        objc_setAssociatedObject(view,&gkModelPressKey,@(pressed),OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        GKApplyKeyLabel(view);
    }
}
static void GKInstallModelFeedback(void) {
    Class cls=NSClassFromString(@"UIKeyboardLayoutStar");
    SEL sel=NSSelectorFromString(@"setActiveKey:");
    Method method=GKOwnMethod(cls,sel);
    if(!method||!GKSignature(cls,sel,"v",@[@"@"]))return;
    IMP original=method_getImplementation(method);
    method_setImplementation(method,imp_implementationWithBlock(^(UIView *self,id key){
        ((void(*)(id,SEL,id))original)(self,sel,key);
        GKSyncActiveKey(self);
    }));
}
