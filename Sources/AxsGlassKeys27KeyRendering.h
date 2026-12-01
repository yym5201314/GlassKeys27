// Modify render traits before UIKit composites static letter keys into split images.
// Never change UIKBTree representedString, hit regions or key actions.
#import <objc/message.h>

static char gkRenderedTraits;
static BOOL GKSignature(Class cls, SEL sel, const char *ret, NSArray<NSString *> *args) {
    Method m=class_getInstanceMethod(cls,sel);
    if(!m)return NO;
    NSMethodSignature *s=[NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(m)];
    if(strcmp(s.methodReturnType,ret)||s.numberOfArguments!=args.count+2)return NO;
    for(NSUInteger i=0;i<args.count;i++)
        if(strcmp([s getArgumentTypeAtIndex:i+2],args[i].UTF8String))return NO;
    return YES;
}
static id GKObject(id obj, NSString *name) {
    SEL sel=NSSelectorFromString(name);
    if(!obj||!GKSignature(object_getClass(obj),sel,"@",@[]))return nil;
    return ((id(*)(id,SEL))objc_msgSend)(obj,sel);
}
static void GKObjectSet(id obj,NSString *name,id value) {
    SEL sel=NSSelectorFromString(name);
    if(obj&&GKSignature(object_getClass(obj),sel,"v",@[@"@"]))
        ((void(*)(id,SEL,id))objc_msgSend)(obj,sel,value);
}
static void GKDoubleSet(id obj,NSString *name,double value) {
    SEL sel=NSSelectorFromString(name);
    if(obj&&GKSignature(object_getClass(obj),sel,"v",@[@"d"]))
        ((void(*)(id,SEL,double))objc_msgSend)(obj,sel,value);
}
static void GKBoolSet(id obj,NSString *name,BOOL value) {
    SEL sel=NSSelectorFromString(name);
    if(obj&&GKSignature(object_getClass(obj),sel,"v",@[@(@encode(BOOL))]))
        ((void(*)(id,SEL,BOOL))objc_msgSend)(obj,sel,value);
}
static BOOL GKBool(id obj,NSString *name) {
    SEL sel=NSSelectorFromString(name);
    return obj&&GKSignature(object_getClass(obj),sel,@encode(BOOL),@[])&&((BOOL(*)(id,SEL))objc_msgSend)(obj,sel);
}
static id GKCopy(id obj) {
    return [obj respondsToSelector:@selector(copyWithZone:)]?[obj copy]:nil;
}
static id GKModernTraits(id traits, id key) {
    if(!style.enabled||!traits)return traits;
    id geometry=GKObject(traits,@"geometry");
    SEL frameSel=NSSelectorFromString(@"frame");
    if(!geometry||!GKSignature(object_getClass(geometry),frameSel,@encode(CGRect),@[]))return traits;
    CGRect frame=((CGRect(*)(id,SEL))objc_msgSend)(geometry,frameSel);
    if(frame.size.width<10||frame.size.width>430||frame.size.height<20||frame.size.height>80)return traits;
    id result=GKCopy(traits), geo=GKCopy(geometry);
    if(!result||!geo)return traits;
    GKDoubleSet(geo,@"setRoundRectRadius:",MIN(9.0,MIN(frame.size.width,frame.size.height)*0.25));
    NSString *label=GKObject(key,@"displayString");
    BOOL space=[label isEqual:@"空格"],send=[label isEqual:@"发送"];
    if(space||send) {
        id symbol=GKCopy(GKObject(result,@"symbolStyle"));
        if(symbol) {
            GKBoolSet(symbol,@"setUsesSymbolImage:",NO);
            GKDoubleSet(symbol,@"setFontSize:",space?13:26);
            GKDoubleSet(symbol,@"setMinFontSize:",space?13:26);
            if(space)GKDoubleSet(symbol,@"setTextOpacity:",0.28);
            GKObjectSet(result,@"setSymbolStyle:",symbol);
        }
        SEL getRect=NSSelectorFromString(@"symbolFrame"),setRect=NSSelectorFromString(@"setSymbolFrame:");
        if(space&&GKSignature(object_getClass(geo),getRect,@encode(CGRect),@[])&&GKSignature(object_getClass(geo),setRect,"v",@[@(@encode(CGRect))])) {
            CGRect r=((CGRect(*)(id,SEL))objc_msgSend)(geo,getRect);
            if(r.size.width>30&&r.size.height>19) {
                r=CGRectMake(CGRectGetMaxX(r)-19,CGRectGetMaxY(r)-19,16,17);
                ((void(*)(id,SEL,CGRect))objc_msgSend)(geo,setRect,r);
            }
        }
    }
    double radius=MIN(9.0,MIN(frame.size.width,frame.size.height)*0.25);
    GKDoubleSet(geo,@"setLayeredBackgroundRoundRectRadius:",radius);
    GKDoubleSet(geo,@"setLayeredForegroundRoundRectRadius:",radius);
    GKDoubleSet(result,@"setFloatingContentViewShadowOpacity:",0);
    GKObjectSet(result,@"setGeometry:",geo);
    NSString *hash=GKObject(result,@"hashString");
    if([hash isKindOfClass:NSString.class]&&![hash hasSuffix:@"-GK26"])
        GKObjectSet(result,@"setHashString:",[hash stringByAppendingString:@"-GK26"]);
    objc_setAssociatedObject(result,&gkRenderedTraits,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return result;
}
static BOOL GKModernMarked(id traits) {
    if(objc_getAssociatedObject(traits,&gkRenderedTraits))return YES;
    NSString *hash=GKObject(traits,@"hashString");
    return [hash isKindOfClass:NSString.class]&&[hash hasSuffix:@"-GK26"];
}
// Only replace methods actually owned by a class, avoiding inherited-hook recursion.
static Method GKOwnMethod(Class cls,SEL selector) {
    unsigned n=0;Method *list=class_copyMethodList(cls,&n);Method found=NULL;
    for(unsigned i=0;i<n;i++)if(method_getName(list[i])==selector){found=list[i];break;}
    free(list);return found;
}
static void GKInstallKeyRendering(void) {
    Class base=NSClassFromString(@"UIKBRenderFactory");
    if(!base)return;
    unsigned count=0;Class *classes=objc_copyClassList(&count);
    for(unsigned i=0;i<count;i++) {
        Class cls=classes[i], ancestor=cls;
        while(ancestor&&ancestor!=base)ancestor=class_getSuperclass(ancestor);
        if(!ancestor)continue;
        SEL traitsSel=NSSelectorFromString(@"traitsForKey:onKeyplane:");
        Method m=GKOwnMethod(cls,traitsSel);
        if(m&&GKSignature(cls,traitsSel,"@",@[@"@",@"@"])) {
            IMP original=method_getImplementation(m);
            method_setImplementation(m,imp_implementationWithBlock(^id(id self,id key,id plane){
                id raw=((id(*)(id,SEL,id,id))original)(self,traitsSel,key,plane);
                id result=GKModernTraits(raw,key);
                NSString *name=[GKObject(key,@"name") lowercaseString],*label=GKObject(key,@"displayString");
                BOOL control=[@[@"123",@"#+=",@"拼音"] containsObject:label?:@""];
                for(NSString *token in @[@"shift",@"delete",@"emoji",@"international"])if([name containsString:token])control=YES;
                if(style.enabled&&result!=raw&&control&&GKBool(GKObject(self,@"renderConfig"),@"lightKeyboard")) {
                    id keys=GKObject(plane,@"keys");
                    if([keys isKindOfClass:NSArray.class]||[keys isKindOfClass:NSSet.class]) {
                        for(id ordinary in keys) {
                            NSString *letter=GKObject(ordinary,@"displayString");
                            if(![letter isKindOfClass:NSString.class]||letter.length!=1)continue;
                            unichar ch=[letter characterAtIndex:0];if(!((ch>='a'&&ch<='z')||(ch>='A'&&ch<='Z')||(ch>='0'&&ch<='9')))continue;
                            id normal=((id(*)(id,SEL,id,id))original)(self,traitsSel,ordinary,plane);
                            if(!GKObject(normal,@"backgroundGradient")&&!GKObject(normal,@"layeredForegroundGradient"))continue;
                            GKObjectSet(result,@"setBackgroundGradient:",GKObject(normal,@"backgroundGradient"));
                            GKObjectSet(result,@"setLayeredBackgroundGradient:",GKObject(normal,@"layeredBackgroundGradient"));
                            GKObjectSet(result,@"setLayeredForegroundGradient:",GKObject(normal,@"layeredForegroundGradient"));
                            GKBoolSet(result,@"setControlOpacities:",GKBool(normal,@"controlOpacities"));
                            break;
                        }
                    }
                }
                return result;
            }));
        }
        SEL hashSel=NSSelectorFromString(@"traitsHashStringForKey:withGeometry:withSymbolStyle:controlOpacities:blurBlending:");
        m=GKOwnMethod(cls,hashSel);
        if(m&&GKSignature(cls,hashSel,"@",@[@"@",@"@",@"@",@(@encode(BOOL)),@(@encode(BOOL))])) {
            IMP original=method_getImplementation(m);
            method_setImplementation(m,imp_implementationWithBlock(^id(id self,id key,id geo,id symbol,BOOL control,BOOL blur){
                id hash=((id(*)(id,SEL,id,id,id,BOOL,BOOL))original)(self,hashSel,key,geo,symbol,control,blur);
                return style.enabled&&[hash isKindOfClass:NSString.class]?[hash stringByAppendingString:@"-GK26"]:hash;
            }));
        }
        SEL radiusSel=NSSelectorFromString(@"keyCornerRadius");
        m=GKOwnMethod(cls,radiusSel);
        if(m&&GKSignature(cls,radiusSel,"d",@[])) {
            IMP original=method_getImplementation(m);
            method_setImplementation(m,imp_implementationWithBlock(^double(id self){
                return style.enabled?9.0:((double(*)(id,SEL))original)(self,radiusSel);
            }));
        }
        SEL contentSel=NSSelectorFromString(@"displayContentsForKey:");
        m=GKOwnMethod(cls,contentSel);
        if(m&&GKSignature(cls,contentSel,"@",@[@"@"])) {
            IMP original=method_getImplementation(m);
            method_setImplementation(m,imp_implementationWithBlock(^id(id self,id key){
                id contents=((id(*)(id,SEL,id))original)(self,contentSel,key);
                if(!style.enabled)return contents;
                NSString *label=GKObject(contents,@"displayString");
                BOOL space=[label isEqual:@"空格"],send=[label isEqual:@"发送"];
                if(!space&&!send)return contents;
                // Display contents are shared with the system cache. Clone all declared
                // properties; abandon the edit if any property cannot be copied.
                id clone=[[object_getClass(contents) alloc] init];
                BOOL valid=clone!=nil;
                for(Class c=object_getClass(contents);valid&&c&&c!=NSObject.class;c=class_getSuperclass(c)) {
                    unsigned n=0;objc_property_t *props=class_copyPropertyList(c,&n);
                    @try {
                        for(unsigned j=0;j<n;j++) {
                            const char *attrs=property_getAttributes(props[j]);
                            if(strstr(attrs,",R"))continue;
                            NSString *name=@(property_getName(props[j]));
                            [clone setValue:[contents valueForKey:name] forKey:name];
                        }
                    } @catch(NSException *e) { valid=NO; }
                    free(props);
                }
                if(!valid||!GKSignature(object_getClass(clone),NSSelectorFromString(@"setDisplayString:"),"v",@[@"@"]))return contents;
                GKObjectSet(clone,@"setDisplayString:",space?@"拼":@"↑");
                GKObjectSet(clone,@"setDisplayStringImage:",nil);
                GKBoolSet(clone,@"setForceImageKeycap:",NO);
                GKBoolSet(clone,@"setStringKeycapOverImage:",YES);
                return clone;
            }));
        }

    }
    free(classes);
    Class renderer=NSClassFromString(@"UIKBRenderer");
    for(NSString *cacheName in @[@"loadCachedImageForHashString:",@"setCacheKey:"]) {
        SEL sel=NSSelectorFromString(cacheName);Method cacheMethod=GKOwnMethod(renderer,sel);
        if(!cacheMethod)continue;
        IMP original=method_getImplementation(cacheMethod);
        id (^cacheKey)(id)=^id(id key){return style.enabled&&[key isKindOfClass:NSString.class]&&![key hasPrefix:@"GK26:"]?[@"GK26:" stringByAppendingString:key]:key;};
        if(GKSignature(renderer,sel,@encode(BOOL),@[@"@"])) {
            method_setImplementation(cacheMethod,imp_implementationWithBlock(^BOOL(id self,id key){return ((BOOL(*)(id,SEL,id))original)(self,sel,cacheKey(key));}));
        } else if(GKSignature(renderer,sel,"v",@[@"@"])) {
            method_setImplementation(cacheMethod,imp_implementationWithBlock(^(id self,id key){((void(*)(id,SEL,id))original)(self,sel,cacheKey(key));}));
        }
    }
    for(NSString *effectName in @[@"renderShadowEffect:withTraits:",@"renderEdgeEffect:withTraits:"]) {
        SEL effectSel=NSSelectorFromString(effectName);
        Method effectMethod=GKOwnMethod(renderer,effectSel);
        if(effectMethod&&GKSignature(renderer,effectSel,"v",@[@"@",@"@"])) {
            IMP original=method_getImplementation(effectMethod);
            method_setImplementation(effectMethod,imp_implementationWithBlock(^(id self,id effect,id traits){
                if(style.enabled&&GKModernMarked(traits))return;
                ((void(*)(id,SEL,id,id))original)(self,effectSel,effect,traits);
            }));
        }
    }
    SEL draw=NSSelectorFromString(@"_drawKeyString:inRect:withStyle:");
    Method m=GKOwnMethod(renderer,draw);
    if(m&&GKSignature(renderer,draw,@encode(BOOL),@[@"@",@(@encode(CGRect)),@"@"])) {
        IMP original=method_getImplementation(m);
        method_setImplementation(m,imp_implementationWithBlock(^BOOL(id self,id text,CGRect rect,id textStyle){
            if(style.enabled&&[text isKindOfClass:NSString.class]) {
                BOOL space=[text isEqualToString:@"空格"], send=[text isEqualToString:@"发送"];
                if(space||send) {
                    id modified=GKCopy(textStyle);
                    if(modified) {
                        text=space?@"拼":@"↑";
                        if(space) {
                            rect=CGRectMake(CGRectGetMaxX(rect)-19,CGRectGetMaxY(rect)-19,16,17);
                            GKDoubleSet(modified,@"setFontSize:",13);
                            GKDoubleSet(modified,@"setMinFontSize:",13);
                            GKDoubleSet(modified,@"setTextOpacity:",0.28);
                        } else {
                            GKDoubleSet(modified,@"setFontSize:",26);
                            GKDoubleSet(modified,@"setMinFontSize:",26);
                        }
                        textStyle=modified;
                    }
                }
            }
            return ((BOOL(*)(id,SEL,id,CGRect,id))original)(self,draw,text,rect,textStyle);
        }));
    }
}
