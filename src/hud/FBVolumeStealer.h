//
//  FBVolumeStealer.h
//
//  NutNoi 0.2.39: bắt phím âm lượng thật bằng audio session (ý tưởng từ
//  blladnar/RBVolumeButtons nhưng viết lại theo API còn dùng được trên iOS 16).
//  Phím tăng = upBlock, phím giảm = downBlock; âm lượng thật được trả về như cũ.
//
#import <UIKit/UIKit.h>

#ifdef __cplusplus
extern "C" {
#endif

void FBStartVolumeStealing(UIWindow *window, dispatch_block_t up, dispatch_block_t down);

#ifdef __cplusplus
}
#endif
