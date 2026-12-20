//
//  FBVolumeStealer.mm
//
//  Bắt phím âm lượng thật trên iOS 16:
//    · theo dõi [AVAudioSession sharedInstance].outputVolume (KVO) — phím cứng đổi nó;
//    · giữ một MPVolumeView (giấu ngoài màn hình) để đặt lại âm lượng về như cũ;
//    · báo lên/xuống cho phần nút nổi qua block.
//
#import "FBVolumeStealer.h"
#import "FBLog.h"
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>

@interface FBVolumeStealer : NSObject
@property (nonatomic, copy) dispatch_block_t upBlock;
@property (nonatomic, copy) dispatch_block_t downBlock;
@property (nonatomic, strong) MPVolumeView *volumeView;
@property (nonatomic, assign) float restoreVolume;
@property (nonatomic, assign) BOOL resetting;
@end

@implementation FBVolumeStealer

- (UISlider *)slider
{
    for (UIView *v in self.volumeView.subviews) {
        if ([v isKindOfClass:[UISlider class]]) return (UISlider *)v;
    }
    return nil;
}

- (void)observeValueForKeyPath:(NSString *)keyPath
                      ofObject:(id)object
                        change:(NSDictionary<NSKeyValueChangeKey, id> *)change
                       context:(void *)context
{
    if (![keyPath isEqualToString:@"outputVolume"]) {
        [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
        return;
    }
    float v = [change[NSKeyValueChangeNewKey] floatValue];
    // 0.2.42: bỏ cờ "đang trả lại" (nó nuốt mất lần bấm sau).
    //   Nhận ra thay đổi do CHÍNH MÌNH trả lại bằng giá trị: trùng giá trị cũ = bỏ qua.
    if (fabsf(v - self.restoreVolume) < 0.001f) {
        return;
    }
    dispatch_block_t action = nil;
    if (v > self.restoreVolume + 0.001) {
        action = self.upBlock;
    } else if (v < self.restoreVolume - 0.001) {
        action = self.downBlock;
    }
    // Trả âm lượng về như cũ để không đổi âm lượng thật.
    UISlider *s = [self slider];
    if (s) {
        s.value = self.restoreVolume;
        [s sendActionsForControlEvents:UIControlEventTouchUpInside];
    }
    FBLog(@"volume: %.2f -> %.2f (%@)", self.restoreVolume, v,
          action == self.upBlock ? @"tang" : (action == self.downBlock ? @"giam" : @"khong"));
    if (action) action();
}

@end

static FBVolumeStealer *sStealer = nil;

void FBStartVolumeStealing(UIWindow *window, dispatch_block_t up, dispatch_block_t down)
{
    if (sStealer || !window) return;
    AVAudioSession *session = [AVAudioSession sharedInstance];
    NSError *err = nil;
    [session setActive:YES withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation error:&err];
    if (err) FBLog(@"volume: kich hoat audio loi: %@", err.localizedDescription);

    sStealer = [FBVolumeStealer new];
    sStealer.upBlock = up;
    sStealer.downBlock = down;
    sStealer.volumeView = [[MPVolumeView alloc] initWithFrame:CGRectMake(-1000, -1000, 10, 10)];
    [window addSubview:sStealer.volumeView];
    sStealer.restoreVolume = session.outputVolume;
    // 0.2.42: nếu đang ở mức tối đa/tối thiểu thì phím tăng/giảm không đổi gì
    //   -> không có tín hiệu -> "bấm bị hụt". Néo về 95%/5% trước (như RBVolumeButtons).
    UISlider *sl = [sStealer slider];
    if (sl) {
        if (sStealer.restoreVolume >= 0.99f) {
            sl.value = 0.95f;
            [sl sendActionsForControlEvents:UIControlEventTouchUpInside];
            sStealer.restoreVolume = 0.95f;
            FBLog(@"volume: dang o muc toi da, tam ha xuong 0.95");
        } else if (sStealer.restoreVolume <= 0.01f) {
            sl.value = 0.05f;
            [sl sendActionsForControlEvents:UIControlEventTouchUpInside];
            sStealer.restoreVolume = 0.05f;
            FBLog(@"volume: dang o muc toi thieu, tam nang len 0.05");
        }
    }
    [session addObserver:sStealer
              forKeyPath:@"outputVolume"
                 options:NSKeyValueObservingOptionNew
                 context:NULL];
    FBLog(@"volume: bat dau nghe phim am luong (hien tai %.2f)", sStealer.restoreVolume);
}
