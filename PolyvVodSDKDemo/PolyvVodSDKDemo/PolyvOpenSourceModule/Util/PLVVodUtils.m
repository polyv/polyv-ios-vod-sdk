//
//  PLVVodUtils.m
//  PolyvVodSDKDemo
//
//  Created by MissYasiky on 2020/8/14.
//  Copyright © 2020 POLYV. All rights reserved.
//

#import "PLVVodUtils.h"

@implementation PLVVodUtils

+ (void)changeDeviceOrientation:(UIInterfaceOrientation)orientation {
    [self changeDeviceOrientation:orientation inView:nil];
}

+ (UIWindow *)mainWindow {
    UIWindow *inactiveWindow = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) {
            continue;
        }
        UIWindow *window = ((UIWindowScene *)scene).keyWindow;
        if (window && scene.activationState == UISceneActivationStateForegroundActive) {
            return window;
        }
        if (scene.activationState == UISceneActivationStateForegroundInactive) {
            inactiveWindow = window ?: inactiveWindow;
        }
    }
    return inactiveWindow ?: UIApplication.sharedApplication.keyWindow;
}

+ (UIInterfaceOrientation)interfaceOrientationForView:(UIView *)view {
    UIWindowScene *scene = view.window.windowScene ?: [self mainWindow].windowScene;
    if (!scene) {
        return UIApplication.sharedApplication.statusBarOrientation;
    }
    if (@available(iOS 16.0, *)) {
        return scene.effectiveGeometry.interfaceOrientation;
    }
    return scene.interfaceOrientation;
}

+ (void)changeDeviceOrientation:(UIInterfaceOrientation)orientation inView:(UIView *)view {
    
    if (@available(iOS 16.0, *)) {
#ifdef __IPHONE_16_0
        UIWindow *window = view.window ?: [self mainWindow];
        UIWindowScene *scene = window.windowScene;
        if (!scene) {
            return;
        }
        UIInterfaceOrientationMask mask = UIInterfaceOrientationMaskAllButUpsideDown;
        if (orientation == UIInterfaceOrientationLandscapeLeft ||
            orientation == UIInterfaceOrientationLandscapeRight) {
            mask = UIInterfaceOrientationMaskLandscape;
        }else {
            mask = UIInterfaceOrientationMaskPortrait;
        }
        UIWindowSceneGeometryPreferencesIOS *geometryPreferences = [[UIWindowSceneGeometryPreferencesIOS alloc] initWithInterfaceOrientations:mask];
        UIViewController *controller = window.rootViewController;
        while (controller.presentedViewController) {
            controller = controller.presentedViewController;
        }
        [controller setNeedsUpdateOfSupportedInterfaceOrientations];
        [scene requestGeometryUpdateWithPreferences:geometryPreferences errorHandler:^(NSError * _Nonnull error) {
            NSLog(@"iOS16旋转屏幕错误_%@", error);
        }];
#endif
    }else {
        if ([[UIDevice currentDevice] respondsToSelector:@selector(setOrientation:)]) {
            SEL selector = NSSelectorFromString(@"setOrientation:");
            NSInvocation *invocation = [NSInvocation invocationWithMethodSignature:[UIDevice instanceMethodSignatureForSelector:selector]];
            [invocation setSelector:selector];
            [invocation setTarget:[UIDevice currentDevice]];
            int val = orientation;
            [invocation setArgument:&val atIndex:2];//从2开始，因为0 1 两个参数已经被selector和target占用
            [invocation invoke];
        }
    }
}

/// url safe Base64 编码
+ (NSString *)urlSafeBase64String:(NSString *)inputString {
    NSData *data = [inputString dataUsingEncoding:NSUTF8StringEncoding];
    NSString *base64String = [data base64EncodedStringWithOptions:0];
    base64String = [base64String stringByReplacingOccurrencesOfString:@"/" withString:@"_"];
    base64String = [base64String stringByReplacingOccurrencesOfString:@"+" withString:@"-"];
    return base64String;
}

+ (NSString *)pid {
    long timestamp = (long)([[NSDate date] timeIntervalSince1970] * 1000.0);
    long rendom = arc4random_uniform(1000000) + 1000000;
    
    NSString *pid = [NSString stringWithFormat:@"%zdX%ld", timestamp, rendom];
    return pid;
}

@end
