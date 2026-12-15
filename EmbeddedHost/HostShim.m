#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>

static const NSInteger kSSTButtonTag = 0x53535401;
static id gSSTButtonTarget = nil;

typedef BOOL (*SSTPresentFn)(id, SEL, UIViewController *, BOOL, void (^)(void));

static BOOL SSTHostIsBusy(void) {
    Class managerClass = NSClassFromString(@"RecognitionTranslationManager");
    if (!managerClass) return NO;
    SEL sharedSel = NSSelectorFromString(@"shared");
    if (![managerClass respondsToSelector:sharedSel]) return NO;
    id manager = ((id (*)(id, SEL))objc_msgSend)((id)managerClass, sharedSel);
    if (!manager) return NO;
    SEL recordingSel = NSSelectorFromString(@"isRecording");
    if ([manager respondsToSelector:recordingSel] &&
        ((BOOL (*)(id, SEL))objc_msgSend)(manager, recordingSel)) {
        return YES;
    }
    SEL recognizingSel = NSSelectorFromString(@"isRecognizing");
    if ([manager respondsToSelector:recognizingSel] &&
        ((BOOL (*)(id, SEL))objc_msgSend)(manager, recognizingSel)) {
        return YES;
    }
    return NO;
}

static UIViewController *SSTTopViewController(UIWindow *window) {
    UIViewController *top = window.rootViewController;
    while (top.presentedViewController) {
        top = top.presentedViewController;
    }
    return top;
}

static void SSTInstallButton(UIWindow *window) {
    if (!window || !window.rootViewController) return;
    if (window.windowLevel != UIWindowLevelNormal) return;
    if ([window viewWithTag:kSSTButtonTag]) return;

    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.tag = kSSTButtonTag;
    button.translatesAutoresizingMaskIntoConstraints = NO;
    button.backgroundColor = [UIColor colorWithRed:0.06 green:0.45 blue:0.95 alpha:0.95];
    button.layer.cornerRadius = 18.0;
    button.clipsToBounds = YES;
    [button setTitle:@"随声" forState:UIControlStateNormal];
    [button setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightSemibold];
    [button addTarget:gSSTButtonTarget
               action:@selector(openSuisheng:)
     forControlEvents:UIControlEventTouchUpInside];

    [window addSubview:button];
    [NSLayoutConstraint activateConstraints:@[
        [button.trailingAnchor constraintEqualToAnchor:window.safeAreaLayoutGuide.trailingAnchor constant:-10.0],
        [button.centerYAnchor constraintEqualToAnchor:window.centerYAnchor constant:80.0],
        [button.widthAnchor constraintEqualToConstant:58.0],
        [button.heightAnchor constraintEqualToConstant:36.0]
    ]];
}

static void SSTShowBusyAlert(UIViewController *presenter) {
    if (!presenter || presenter.presentedViewController) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"随声同传"
        message:@"请先结束当前录音、通话或播放，再打开随声同传。"
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"知道了"
        style:UIAlertActionStyleCancel handler:nil]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

@interface SSTFloatingTarget : NSObject
- (void)openSuisheng:(UIButton *)sender;
@end

@implementation SSTFloatingTarget

- (void)openSuisheng:(UIButton *)sender {
    UIWindow *window = sender.window;
    if (!window) return;
    UIViewController *top = SSTTopViewController(window);
    if (!top) return;

    BOOL busy = SSTHostIsBusy();
    if (busy) {
        SSTShowBusyAlert(top);
        return;
    }

    Class interpreterClass = NSClassFromString(@"SSTInterpreter");
    SEL presentSel = NSSelectorFromString(@"presentFrom:hostRecording:onClose:");
    if (!interpreterClass || ![interpreterClass respondsToSelector:presentSel]) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"随声同传"
            message:@"内嵌组件尚未加载。"
            preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"知道了"
            style:UIAlertActionStyleCancel handler:nil]];
        [top presentViewController:alert animated:YES completion:nil];
        return;
    }

    sender.hidden = YES;
    SSTPresentFn present = (SSTPresentFn)(void *)objc_msgSend;
    __weak UIWindow *weakWindow = window;
    BOOL ok = present((id)interpreterClass, presentSel, top, NO, ^{
        dispatch_async(dispatch_get_main_queue(), ^{
            UIWindow *strongWindow = weakWindow;
            UIButton *button = (UIButton *)[strongWindow viewWithTag:kSSTButtonTag];
            if (button) button.hidden = NO;
        });
    });
    if (!ok) {
        sender.hidden = NO;
        SSTShowBusyAlert(top);
    }
}

@end

@interface SSTLoader : NSObject
@end

@implementation SSTLoader

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        gSSTButtonTarget = [[SSTFloatingTarget alloc] init];
        SEL sel = sel_registerName("makeKeyAndVisible");
        Method method = class_getInstanceMethod([UIWindow class], sel);
        Method hook = class_getInstanceMethod([UIWindow class], @selector(sst_makeKeyAndVisible));
        if (method && hook) {
            method_exchangeImplementations(method, hook);
        }
    });
}

@end

@implementation UIWindow (SSTHook)

- (void)sst_makeKeyAndVisible {
    [self sst_makeKeyAndVisible];
    __weak UIWindow *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        SSTInstallButton(weakSelf);
    });
}

@end
