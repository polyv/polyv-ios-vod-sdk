//
//  PLVUploadToast.m
//  PolyvVodSDKDemo
//
//  Created by MissYasiky on 2019/5/15.
//  Copyright © 2019 POLYV. All rights reserved.
//

#import "PLVUploadToast.h"
#import "PLVVodUtils.h"

static BOOL isShowing = NO;

@interface PLVUploadToast ()

@property (nonatomic, strong) UILabel *tipsLabel;

@end

@implementation PLVUploadToast

#pragma mark - LifeCycle

- (instancetype)init {
    self = [super init];
    if (self) {
        self.backgroundColor = [UIColor lightGrayColor];
        
        _tipsLabel = [[UILabel alloc] init];
        _tipsLabel.textAlignment = NSTextAlignmentCenter;
        _tipsLabel.font = [UIFont systemFontOfSize:12];
        [self addSubview:_tipsLabel];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.tipsLabel.frame = self.bounds;
}

#pragma mark - Public

+ (void)showText:(NSString *)text {
    UIWindow *window = [PLVVodUtils mainWindow];
    if (isShowing || !window) {
        return;
    }
    isShowing = YES;
    
    PLVUploadToast *toast = [[PLVUploadToast alloc] init];
    toast.tipsLabel.text = text;
    
    toast.translatesAutoresizingMaskIntoConstraints = NO;
    [window addSubview:toast];
    [NSLayoutConstraint activateConstraints:@[
        [toast.leadingAnchor constraintEqualToAnchor:window.leadingAnchor],
        [toast.trailingAnchor constraintEqualToAnchor:window.trailingAnchor],
        [toast.topAnchor constraintEqualToAnchor:window.safeAreaLayoutGuide.topAnchor],
        [toast.heightAnchor constraintEqualToConstant:20]
    ]];

    [self performSelector:@selector(dismissToast:) withObject:toast afterDelay:3];
}

#pragma mark - Private

+ (void)dismissToast:(PLVUploadToast *)toast {
    [toast removeFromSuperview];
    isShowing = NO;
}

@end
