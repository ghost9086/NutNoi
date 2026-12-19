//
//  SwiftObjCPPBridger.m
//
//  Swift 够不着的 ObjC/C 函数，从这里过一手。
//

#import "SwiftObjCPPBridger.h"
#import <notify.h>
#import <NetworkExtension/NetworkExtension.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "../hud/FBLog.h"

#pragma mark - HUD Functions

extern BOOL IsHUDEnabled(void);
extern void SetHUDEnabled(BOOL isEnabled);
extern void waitForNotification(void (^onFinish)(), BOOL isEnabled);

BOOL IsHUDEnabledBridger(void)
{
    return IsHUDEnabled();
}

void SetHUDEnabledBridger(BOOL isEnabled)
{
    // 每次「开球」都重开一份日志：这一次尝试的全过程才是我们要看的
    if (isEnabled) {
        FBLogReset();
        FBLog(@"=== App 请求启动悬浮球 ===");
    } else {
        FBLog(@"=== App 请求关闭悬浮球 ===");
    }

    SetHUDEnabled(isEnabled);
}

void NNSetDelayEnabled(BOOL enabled)
{
    static int token = 0;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        notify_register_check("com.ghost9086.nutnoi.delaystate", &token);
    });
    if (token != 0) {
        notify_set_state(token, enabled ? 1 : 0);
    }
    notify_post("com.ghost9086.nutnoi.delaystate");
}

#pragma mark - NutNoi VPN

static NSString *const NNTunnelBundleID = @"com.ghost9086.nutnoi.tunnel";

void NNStartVPN(void)
{
    [NETunnelProviderManager loadAllFromPreferencesWithCompletionHandler:^(NSArray<NETunnelProviderManager *> *managers, NSError *error) {
        // Only reuse a manager that belongs to our own tunnel; otherwise a
        // leftover config from another app would be started instead.
        NETunnelProviderManager *m = nil;
        for (NETunnelProviderManager *cand in managers) {
            NETunnelProviderProtocol *p = (NETunnelProviderProtocol *)cand.protocolConfiguration;
            if ([p isKindOfClass:[NETunnelProviderProtocol class]] &&
                [p.providerBundleIdentifier isEqualToString:NNTunnelBundleID]) {
                m = cand;
                break;
            }
        }
        for (NETunnelProviderManager *stale in managers) {
            if (stale != m) {
                [stale removeFromPreferencesWithCompletionHandler:^(NSError *e) {
                    FBLog(@"VPN: da xoa cau hinh cu err=%@", e.localizedDescription);
                }];
            }
        }
        if (!m) m = [[NETunnelProviderManager alloc] init];
        NETunnelProviderProtocol *proto = [[NETunnelProviderProtocol alloc] init];
        proto.providerBundleIdentifier = NNTunnelBundleID;
        proto.serverAddress = @"NutNoi";
        m.protocolConfiguration = proto;
        m.localizedDescription = @"NutNoi";
        m.enabled = YES;
        [m saveToPreferencesWithCompletionHandler:^(NSError *saveErr) {
            if (saveErr) {
                FBLog(@"VPN: loi luu cau hinh: %@", saveErr.localizedDescription);
                return;
            }
            [m loadFromPreferencesWithCompletionHandler:^(NSError *loadErr) {
                NEVPNStatus st = m.connection.status;
                if (st == NEVPNStatusConnected || st == NEVPNStatusConnecting) {
                    FBLog(@"VPN: da chay san (status=%ld)", (long)st);
                    return;
                }
                NSError *startErr = nil;
                BOOL ok = [m.connection startVPNTunnelAndReturnError:&startErr];
                FBLog(@"VPN: bat ok=%d err=%@", ok, startErr.localizedDescription);
            }];
        }];
    }];
}

NSString *NNCollectTunnelLogs(void)
{
  NSString *result = @"(chua chay)";
  @try {
    FBLog(@"VPN: bat dau gom nhat ky duong ham");
    // The tunnel extension cannot write /tmp (its sandbox survives), so it
    // logs into its own container. The app has no-sandbox, so on launch it
    // finds that container and copies the log out for the user.
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *containers = @"/var/mobile/Containers/Data/Application";
    NSArray *dirs = [fm contentsOfDirectoryAtPath:containers error:nil];
    FBLog(@"VPN: so container = %lu", (unsigned long)dirs.count);
    NSMutableString *merged = [NSMutableString string];
    for (NSString *d in dirs) {
        NSString *base = [containers stringByAppendingPathComponent:d];
        NSString *metaPath = [base stringByAppendingPathComponent:@".com.apple.mobile_container_manager.metadata.plist"];
        // Only read metadata we can stat and that is a sane size; a corrupt
        // or exotic file here has crashed the process before.
        NSDictionary *attrs = [fm attributesOfItemAtPath:metaPath error:nil];
        if (!attrs) continue;
        if ([attrs[NSFileSize] unsignedLongLongValue] > 1024 * 1024) continue;
        NSDictionary *meta = [NSDictionary dictionaryWithContentsOfFile:metaPath];
        if (![meta isKindOfClass:[NSDictionary class]]) continue;
        NSString *ident = meta[@"MCMMetadataIdentifier"];
        // Both tunnel providers: the one embedded in this app and the
        // standalone NutNoiVPN app's extension.
        if (![ident isEqualToString:NNTunnelBundleID] &&
            ![ident isEqualToString:@"com.ghost9086.nutnoivpn.tunnel"]) continue;
        NSString *logPath = [[base stringByAppendingPathComponent:@"tmp"]
                             stringByAppendingPathComponent:@"NutNoiVPN-tunnel.log"];
        NSString *content = [NSString stringWithContentsOfFile:logPath encoding:NSUTF8StringEncoding error:nil];
        if (content.length) [merged appendFormat:@"--- %@ ---\n%@\n", logPath, content];
    }
    // Crash reports tell us why the extension died when it never logs.
    NSArray *crashDirs = @[
        @"/var/mobile/Library/Logs/CrashReporter",
        @"/var/containers/Shared/SystemGroup/systemgroup.com.apple.osanalytics/Library/Logs/CrashReporter",
    ];
    for (NSString *crashDir in crashDirs) {
        NSArray *crashFiles = [fm contentsOfDirectoryAtPath:crashDir error:nil];
        for (NSString *cf in crashFiles) {
            if (!([cf hasPrefix:@"PacketTunnel"] || [cf hasPrefix:@"NutNoi"] || [cf hasPrefix:@"FloatingBall"])) continue;
            NSString *full = [crashDir stringByAppendingPathComponent:cf];
            NSString *content = [NSString stringWithContentsOfFile:full encoding:NSUTF8StringEncoding error:nil];
            if (!content.length) continue;
            if (content.length > 4000) content = [content substringToIndex:4000];
            [merged appendFormat:@"--- CRASH %@ ---\n%@\n", full, content];
        }
    }

    if (merged.length) {
        [merged writeToFile:@"/tmp/NutNoiVPN-tunnel.log" atomically:YES encoding:NSUTF8StringEncoding error:nil];
        FBLog(@"VPN: da gom nhat ky duong ham (%lu ky tu)", (unsigned long)merged.length);
        result = merged;
    } else {
        FBLog(@"VPN: chua tim thay nhat ky cua duong ham");
        result = [NSString stringWithFormat:@"(khong tim thay nhat ky duong ham; so container=%lu)", (unsigned long)dirs.count];
    }
  } @catch (NSException *ex) {
    FBLog(@"VPN: gom nhat ky loi %@ %@", ex.name, ex.reason);
    result = [NSString stringWithFormat:@"(loi khi gom: %@)", ex.reason];
  }
  return result;
}

void NNStopVPN(void)
{
    [NETunnelProviderManager loadAllFromPreferencesWithCompletionHandler:^(NSArray<NETunnelProviderManager *> *managers, NSError *error) {
        NETunnelProviderManager *m = managers.firstObject;
        if (!m) return;
        [m.connection stopVPNTunnel];
        FBLog(@"VPN: da yeu cau tat");
    }];
}

void waitForNotificationBridger(void (^onFinish)(), BOOL isEnabled)
{
    waitForNotification(onFinish, isEnabled);
}

#pragma mark - Notifications

void FBPostNotify(const char *name)
{
    if (name) notify_post(name);
}

// 与 hud-prefix.pch 的 NOTIFY_RELOAD_HUD 保持一致
NSString *const FBNotifyReloadHUD = @NOTIFY_RELOAD_HUD;

#pragma mark - 已安装的 App 列表

NSArray<NSDictionary<NSString *, NSString *> *> *FBInstalledApps(void)
{
    // 私有类一律走字符串（见 FBSystemActions.mm 里的说明）：
    // 直接写类名会让链接期去解析符号，objc_getClass 只是个查找。
    Class wsClass = objc_getClass("LSApplicationWorkspace");
    if (!wsClass) return @[];

    id ws = [(id)wsClass performSelector:@selector(defaultWorkspace)];
    SEL listSel = NSSelectorFromString(@"allInstalledApplications");
    if (!ws || ![ws respondsToSelector:listSel]) return @[];

    NSArray *apps = ((id (*)(id, SEL))objc_msgSend)(ws, listSel);
    if (![apps isKindOfClass:[NSArray class]]) return @[];

    NSMutableArray *out = [NSMutableArray array];
    for (id proxy in apps) {
        NSString *bid  = ((id (*)(id, SEL))objc_msgSend)(proxy, NSSelectorFromString(@"applicationIdentifier"));
        NSString *name = ((id (*)(id, SEL))objc_msgSend)(proxy, NSSelectorFromString(@"localizedName"));
        if (![bid isKindOfClass:[NSString class]] || bid.length == 0) continue;
        if (![name isKindOfClass:[NSString class]] || name.length == 0) continue;
        [out addObject:@{ @"id": bid, @"name": name }];
    }

    return [out sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [a[@"name"] localizedCompare:b[@"name"]];
    }];
}

#pragma mark - 0.1.47：App 的 URL schemes

NSArray<NSString *> *FBAppURLSchemes(NSString *bundleID)
{
    if (![bundleID isKindOfClass:[NSString class]] || bundleID.length == 0) return @[];

    Class wsClass = objc_getClass("LSApplicationWorkspace");
    if (!wsClass) return @[];
    id ws = [(id)wsClass performSelector:@selector(defaultWorkspace)];
    if (!ws) return @[];

    // ① 按 bundleID 直接拿 proxy
    id proxy = nil;
    SEL byId = NSSelectorFromString(@"applicationProxyForIdentifier:");
    if ([ws respondsToSelector:byId]) {
        proxy = ((id (*)(id, SEL, NSString *))objc_msgSend)(ws, byId, bundleID);
    }
    // ② 退路：遍历已安装列表按 applicationIdentifier 匹配
    if (!proxy) {
        SEL listSel = NSSelectorFromString(@"allInstalledApplications");
        if ([ws respondsToSelector:listSel]) {
            NSArray *all = ((id (*)(id, SEL))objc_msgSend)(ws, listSel);
            if ([all isKindOfClass:[NSArray class]]) {
                SEL idSel = NSSelectorFromString(@"applicationIdentifier");
                for (id p in all) {
                    NSString *bid = ((id (*)(id, SEL))objc_msgSend)(p, idSel);
                    if ([bid isKindOfClass:[NSString class]] && [bid isEqualToString:bundleID]) {
                        proxy = p;
                        break;
                    }
                }
            }
        }
    }
    if (!proxy) return @[];

    // ③ 读它自己的 Info.plist（App 有 no-sandbox，bundle 目录读得到）
    NSURL *bundleURL = ((id (*)(id, SEL))objc_msgSend)(proxy, NSSelectorFromString(@"bundleURL"));
    if (![bundleURL isKindOfClass:[NSURL class]]) return @[];

    NSDictionary *info = [NSDictionary dictionaryWithContentsOfURL:
                          [bundleURL URLByAppendingPathComponent:@"Info.plist"]];
    NSArray *types = info[@"CFBundleURLTypes"];
    if (![types isKindOfClass:[NSArray class]]) return @[];

    NSMutableArray<NSString *> *out = [NSMutableArray array];
    for (id t in types) {
        if (![t isKindOfClass:[NSDictionary class]]) continue;
        NSArray *schemes = ((NSDictionary *)t)[@"CFBundleURLSchemes"];
        if (![schemes isKindOfClass:[NSArray class]]) continue;
        for (id s in schemes) {
            if (![s isKindOfClass:[NSString class]] || [s length] == 0) continue;
            if (![out containsObject:s]) [out addObject:s];
        }
    }
    return out;
}
