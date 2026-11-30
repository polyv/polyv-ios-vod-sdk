//
//  PLVVFloatingPlayerViewController.m
//  PolyvVodSDKDemo
//
//  Created by MissYasiky on 2020/2/25.
//  Copyright © 2020 POLYV. All rights reserved.
//

#import "PLVVFloatingPlayerViewController.h"
#import "PLVVodPlayerSkin.h"
#import "PLVVodSkinPlayerController.h"
#import "PLVVFloatingWindow.h"
#import "PLVVodUtils.h"
#import "PLVPictureInPictureRestoreManager.h"
#import "PLVPictureInPicturePlaceholderView.h"
#import "PLVVodErrorUtil.h"
#import "PLVVodToast.h"
#ifdef PLVCastFeature
#import "PLVCastBusinessManager.h" // 投屏功能管理器
#endif

// 获取导航栏高度
#define NavHight (self.navigationController.navigationBar.frame.size.height + [[UIApplication sharedApplication] statusBarFrame].size.height)

@interface PLVVFloatingPlayerViewController ()<
UIScrollViewDelegate,
PLVVFloatingWindowProtocol
>

@property (nonatomic, copy) NSString *vid;

@property (nonatomic, strong) UIScrollView *scrollView;
// 主播放器所在视图
@property (nonatomic, strong) UIView *playerPlaceholder;
@property (nonatomic, strong) PLVVodPlayerSkin *skinView;
@property (nonatomic, strong) PLVVodSkinPlayerController *player;

@property (nonatomic, assign) BOOL playInFloatingView;

#ifdef PLVCastFeature
@property (nonatomic, strong) PLVCastBusinessManager * castBM; // 投屏功能管理器
#endif

@property (nonatomic, strong) PLVPictureInPicturePlaceholderView *pictureInPicturePlaceholder;

@end


@implementation PLVVFloatingPlayerViewController

#pragma mark - Life Cycle

- (void)dealloc {
#ifdef PLVCastFeature
    // 若需投屏功能，则需以下代码
    [self.castBM quitAllFuntionc];
#endif
    
    [[NSNotificationCenter defaultCenter] postNotificationName:PLVVFloatingPlayerVCLeaveNotification object:nil];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    
    self.view.backgroundColor = [UIColor lightGrayColor];
    self.title = @"视频悬浮小窗播放Demo页";
    
    [self.view addSubview:self.scrollView];
    [self.view addSubview:self.playerPlaceholder];
    __weak typeof (self) weakSelf = self;

    if (_player == nil) { // 使用 vid 初始化时
        self.player = [[PLVVodSkinPlayerController alloc] init];
        self.player.rememberLastPosition = NO;
        self.player.enableBackgroundPlayback = YES;
        self.player.autoplay = YES;
        self.player.enableFloating = YES;
        self.player.seekType = PLVVodPlaySeekTypePrecise;
        self.player.enableKeyFrameSeek = YES;
        self.player.markerViewClick = ^(PLVVodMarkerViewData *markerViewData) {
            [weakSelf showAlert:markerViewData];
        };

        [self setupPlayer];
    } else { // 使用 player 初始化时
        self.vid = self.player.video.vid;
        if (self.navigationController) {
            [self.navigationController setNavigationBarHidden:self.player.playerControl.shouldHideNavigationBar animated:NO];
        }
    }

    [self.player addPlayerOnPlaceholderView:self.playerPlaceholder rootViewController:self];
    /*
    // 需要添加播放器 logo 解开这段注释
    [self addLogo];
     */
    
    // self.player.playerControl 要在调用完 '-addPlayerOnPlaceholderView:rootViewController:' 后才有值
    self.skinView = (PLVVodPlayerSkin *)self.player.playerControl;
    self.skinView.view.hidden = NO;
    
    self.skinView.floatingButtonTouchHandler = ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) {
            return;
        }
        UIView *view = strongSelf.viewIfLoaded;
        UIInterfaceOrientation interfaceOrientation = [PLVVodUtils interfaceOrientationForView:view];
        if (UIInterfaceOrientationIsLandscape(interfaceOrientation)) {
            [PLVVodUtils changeDeviceOrientation:UIInterfaceOrientationPortrait inView:view];
        }
        // 打开画中画
        [strongSelf.player startPictureInPicture];
    };
    
    // 若需投屏功能，则需以下代码来启用投屏
#ifdef PLVCastFeature
    if ([PLVCastBusinessManager authorizationInfoIsLegal]) {
        self.castBM = [[PLVCastBusinessManager alloc] initCastBusinessWithListPlaceholderView:self.view player:self.player];
        [self.castBM setup];
    }
#endif
    
    // 加载知识清单测试数据
    [self reloadKnowledgeListData];
    
    // 画中画状态回调
    [self.player setPictureInPictureStateHandler:^(PLVVodPlayerViewController *player, PLVPictureInPictureState pictureInPictureState) {
        [weakSelf dealPictureInPictureStateHandler:pictureInPictureState];
    }];
    
    // 画中画错误回调
    [self.player setPictureInPictureErrorHandler:^(PLVVodPlayerViewController *player, NSError *error) {
        [weakSelf dealPictureInPictureErrorHandler:error];
    }];
    
    // 跑马灯控制
    self.player.playbackStateHandler = ^(PLVVodPlayerViewController *player) {
        //新版跑马灯的启动暂停控制
        if (player.playbackState == PLVVodPlaybackStatePlaying) {
            [weakSelf.player.marqueeView start];
        }else if (player.playbackState == PLVVodPlaybackStatePaused) {
            [weakSelf.player.marqueeView pause];
        }else if (player.playbackState == PLVVodPlaybackStateStopped) {
            [weakSelf.player.marqueeView stop];
        }
    };
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];

    if ([self.navigationController.viewControllers containsObject:self] ||
        [PLVPictureInPictureRestoreManager sharedInstance].holdingViewController == self) {
        return;
    }

    PLVVodSkinPlayerController *player = self.player;
    if (!player) {
        return;
    }

    PLVVFloatingWindowViewController *floatingWindow = [PLVVFloatingWindow sharedInstance].contentVctrl;
    if (floatingWindow.player == player && !self.playInFloatingView) {
        // 播放器已主动转交给独立悬浮窗。
        return;
    }

    self.player = nil;
    player.pictureInPictureStateHandler = nil;
    player.pictureInPictureErrorHandler = nil;
    if (floatingWindow.player == player) {
        [floatingWindow destroyPlayer];
    } else {
        [player destroyPlayer];
        [player willMoveToParentViewController:nil];
        [player.view removeFromSuperview];
        [player removeFromParentViewController];
    }
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];

    if (!self.player || self.player.parentViewController != self || self.playInFloatingView) {
        return;
    }

    PLVVFloatingWindow *floatingWindow = [PLVVFloatingWindow sharedInstance];
    if (floatingWindow.contentVctrl.player == self.player) {
        [floatingWindow.contentVctrl removePlayer];
        [floatingWindow reset];
    }
}

/// 画中画状态回调
- (void)dealPictureInPictureStateHandler:(PLVPictureInPictureState)pictureInPictureState {
    if (pictureInPictureState == PLVPictureInPictureStateDidStart) {
        // 画中画已经开启
        
        // 添加占位图
        self.pictureInPicturePlaceholder.frame = self.player.view.bounds;
        [self.player.view addSubview:self.pictureInPicturePlaceholder];
        // 设定画中画恢复逻辑的处理者为PLVPictureInPictureRestoreManager
        [PLVPictureInPictureManager sharedInstance].restoreDelegate = [PLVPictureInPictureRestoreManager sharedInstance];
        [PLVPictureInPictureRestoreManager sharedInstance].holdingViewController = self;
    
        [self.navigationController popViewControllerAnimated:YES];
    }
    else if (pictureInPictureState == PLVPictureInPictureStateDidEnd) {
        // 画中画已经关闭
        
        // 移除占位图
        [self.pictureInPicturePlaceholder removeFromSuperview];
        // 清理恢复逻辑的处理者
        [[PLVPictureInPictureRestoreManager sharedInstance] cleanRestoreManager];
    }
}

/// 画中画错误回调
- (void)dealPictureInPictureErrorHandler:(NSError *)error {
    if ([error.domain isEqualToString:PLVVodErrorDomain]) {
        NSString *message = [NSString stringWithFormat:@"%@，已为您自动切换悬浮窗。", [PLVVodErrorUtil getErrorMsgWithCode:error.code]];
        [PLVVodToast showMessage:message];
    }else {
        NSString *message = [NSString stringWithFormat:@"%@，已为您自动切换悬浮窗。", error.localizedFailureReason];
        [PLVVodToast showMessage:message];
    }
    
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [weakSelf openFloatingWindow];
    });
}

- (void)openFloatingWindow {
    if (!self.player || self.navigationController.topViewController != self) {
        return;
    }

    UIInterfaceOrientation interfaceOrientation = [PLVVodUtils interfaceOrientationForView:self.viewIfLoaded];
    if (UIInterfaceOrientationIsLandscape(interfaceOrientation)) {
        [PLVVodUtils changeDeviceOrientation:UIInterfaceOrientationPortrait inView:self.viewIfLoaded];
    }
    [[PLVVFloatingWindow sharedInstance].contentVctrl addPlayer:self.player partnerViewController:nil];
    [self.navigationController popViewControllerAnimated:YES];
}

/// 加载知识清单测试数据
- (void)reloadKnowledgeListData {
    NSMutableArray *typeList = [NSMutableArray arrayWithCapacity:10];
    for (int k = 0; k < 5; k++) {
        
        NSMutableArray *keyList = [NSMutableArray arrayWithCapacity:10];
        for (int j = 0; j < 10; j++) {
            NSMutableArray *pointList = [NSMutableArray arrayWithCapacity:10];
            for (int i = 0; i < 10; i++) {
                PLVKnowledgePoint *point = [[PLVKnowledgePoint alloc]init];
                point.name = [NSString stringWithFormat:@"%d_%d_%d_知识点知识点知识点", k, j, i];
                point.time = i * 10;
                [pointList addObject:point];
            }
            
            PLVKnowledgeWorkKey *key = [[PLVKnowledgeWorkKey alloc]init];
            key.name = [NSString stringWithFormat:@"%d_%d_二级分类", k, j];
            key.knowledgePoints = pointList;
            [keyList addObject:key];
        }
        
        PLVKnowledgeWorkType *type = [[PLVKnowledgeWorkType alloc]init];
        type.name = [NSString stringWithFormat:@"%d_一级分类", k];
        type.knowledgeWorkKeys = keyList;
        [typeList addObject:type];
    }
    
    PLVKnowledgeModel *knowledgeModel = [[PLVKnowledgeModel alloc]init];
    knowledgeModel.knowledgeWorkTypes = typeList;
    knowledgeModel.fullScreenStyle = YES;
    knowledgeModel.buttonName = @"知识点";
    
    // 给播放器设置知识点数据
    self.player.knowledgeModel = knowledgeModel;
}

#pragma mark - Override

- (void)viewWillTransitionToSize:(CGSize)size withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)coordinator {
    [super viewWillTransitionToSize:size withTransitionCoordinator:coordinator];
    if (@available(iOS 16.0, *)) {
        if (CGAffineTransformIsIdentity(coordinator.targetTransform)) {
            return;
        }

        BOOL landscape = size.width > size.height;
        [coordinator animateAlongsideTransition:^(id<UIViewControllerTransitionCoordinatorContext> context) {
            [self.player updateFullscreenLayoutForLandscape:landscape];
            [self.view layoutIfNeeded];
        } completion:^(id<UIViewControllerTransitionCoordinatorContext> context) {
            if (context.isCancelled) {
                UIInterfaceOrientation orientation = [PLVVodUtils interfaceOrientationForView:self.viewIfLoaded];
                if (orientation != UIInterfaceOrientationUnknown) {
                    [self.player updateFullscreenLayoutForLandscape:UIInterfaceOrientationIsLandscape(orientation)];
                }
            }
        }];
    }
}

- (BOOL)prefersStatusBarHidden {
    return self.player.prefersStatusBarHidden;
}

- (UIStatusBarStyle)preferredStatusBarStyle {
    return self.player.preferredStatusBarStyle;
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations{
    return UIInterfaceOrientationMaskAllButUpsideDown;
}

- (BOOL)shouldAutorotate{
    return !self.player.isLockScreen;
}

#pragma mark - Getter & Setter

- (UIScrollView *)scrollView {
    if (!_scrollView) {
        CGFloat screenWidth = MIN(PLV_ScreenWidth, PLV_ScreenHeight);
        CGFloat screenHeight = MAX(PLV_ScreenWidth, PLV_ScreenHeight);
        _scrollView = [[UIScrollView alloc] initWithFrame:CGRectMake(0, NavHight, screenWidth, screenHeight - NavHight)];
        _scrollView.contentSize = CGSizeMake(_scrollView.frame.size.width, _scrollView.frame.size.height * 2);
        _scrollView.delegate = self;
    }
    return _scrollView;
}

- (UIView *)playerPlaceholder {
    if (!_playerPlaceholder) {
        CGFloat width = self.scrollView.frame.size.width;
        _playerPlaceholder = [[UIView alloc] initWithFrame:CGRectMake(0, NavHight, width, width * 9 / 16)];
    }
    return _playerPlaceholder;
}

- (PLVPictureInPicturePlaceholderView *)pictureInPicturePlaceholder {
    if (!_pictureInPicturePlaceholder) {
        _pictureInPicturePlaceholder = [[PLVPictureInPicturePlaceholderView alloc]init];
        _pictureInPicturePlaceholder.autoresizingMask = UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    }
    return _pictureInPicturePlaceholder;
}

#pragma mark - Initialize

- (instancetype)initWithVid:(NSString *)vid {
    self = [self init];
    if (self) {
        _vid = vid;
    }
    return self;
}

- (instancetype)initWithPlayer:(PLVVodSkinPlayerController *)player {
    self = [self init];
    if (self) {
        _player = player;
    }
    return self;
}

- (void)setupPlayer {
    // 当前页面只考虑在线视频播放方式，离线播放参考 PLVSimpleDetailController 页面
    NSString *vid = self.vid;
    
    __weak typeof(self) weakSelf = self;
    [PLVPictureInPictureManager sharedInstance].requiresLinearPlayback = YES;
    [PLVVodVideo requestVideoWithVid:vid completion:^(PLVVodVideo *video, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            PLVVodSkinPlayerController *player = weakSelf.player;
            if (!player) {
                return;
            }

            if (error) {
                player.vid = vid; // 用于播放重试
                if (player.playerErrorHandler) {
                    player.playerErrorHandler(player, error);
                }
            } else {
                [player setVideo:video quality:video.preferredQuality];
            }
        });
    }];
}

/*
// 需要添加播放器 logo 解开这段注释，在这里自定义需要的logo
- (void)addLogo {
    PLVVodPlayerLogo *playerLogo = [[PLVVodPlayerLogo alloc] init];
    
    PLVVodPlayerLogoParam *vodLogoParam = [[PLVVodPlayerLogoParam alloc] init];
    vodLogoParam.logoWidthScale = 0.2;
    vodLogoParam.logoHeightScale = 0.2;
    vodLogoParam.logoUrl = @"https://wwwimg.polyv.net/assets/dist/images/web3.0/doc-home/logo-vod.png";
    [playerLogo insertLogoWithParam:vodLogoParam];
    
    PLVVodPlayerLogoParam *polyvLogoParam = [[PLVVodPlayerLogoParam alloc] init];
    polyvLogoParam.logoWidthScale = 0.1;
    polyvLogoParam.logoHeightScale = 0.1;
    polyvLogoParam.logoAlpha = 0.5;
    polyvLogoParam.position = PLVVodPlayerLogoPositionLeftDown;
    polyvLogoParam.logoUrl = @"https://wwwimg.polyv.net/assets/certificate/polyv-logo.jpeg";
    [playerLogo insertLogoWithParam:polyvLogoParam];
    
    [self.player addPlayerLogo:playerLogo];
}
*/

#pragma mark - UIScrollView Delegate

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    if (!self.player) {
        return;
    }

    // 按照 SDK 的布局方式，只有改变 playerPlaceholder 的 frame 才能让播放器跟随 scrollView 滚动
    CGRect playerHolderRect = self.playerPlaceholder.frame;
    playerHolderRect.origin.y =  self.scrollView.frame.origin.y - scrollView.contentOffset.y;
    self.playerPlaceholder.frame = playerHolderRect;
    
    // 当主播放器移出设备界面时，在小播放器上继续播放
    if (self.playerPlaceholder.frame.origin.y + self.playerPlaceholder.frame.size.height <= NavHight && !self.playInFloatingView) {
        self.playInFloatingView = YES;
        self.player.marqueeView.hidden = YES;
        
        [[PLVVFloatingWindow sharedInstance].contentVctrl addPlayer:self.player partnerViewController:self];
    } else if (self.playerPlaceholder.frame.origin.y + self.playerPlaceholder.frame.size.height > NavHight && self.playInFloatingView) {
        self.playInFloatingView = NO;
        self.player.marqueeView.hidden = NO;
        
        [self.player addPlayerOnPlaceholderView:self.playerPlaceholder rootViewController:self];
        [[PLVVFloatingWindow sharedInstance].contentVctrl removePlayer];
        if (self.player.teaserState != PLVVodAssetStatePlaying &&
            self.player.adPlayer.state != PLVVodAssetStatePlaying) {
            self.skinView.view.hidden = NO;
        }
    }
}

/// 显示打点标签信息
- (void)showAlert:(PLVVodMarkerViewData *)data{
    UIAlertController *alertController = [UIAlertController alertControllerWithTitle:@"点击了打点标签"
                                                                           message:data.title
                                                                    preferredStyle:UIAlertControllerStyleAlert];
    
    UIAlertAction *okAction = [UIAlertAction actionWithTitle:@"确定"
                                                      style:UIAlertActionStyleDefault
                                                    handler:^(UIAlertAction * _Nonnull action) {
       
    }];
    
    [alertController addAction:okAction];
    [self presentViewController:alertController animated:YES completion:nil];
}


#pragma mark - PLVVFloatingWindow Protocol

// 点击悬浮窗上的 exchange 按钮回调事件
- (void)exchangePlayer {
    self.scrollView.contentOffset = CGPointMake(0, 0);
}

@end
