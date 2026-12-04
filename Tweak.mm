#import <UIKit/UIKit.h>
#import "src/Overlay.h"

__attribute__((constructor))
static void ImGuiOverlayInitialize(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)), // 2'yi 5 yaptık
                   dispatch_get_main_queue(), ^{
        [[OverlayController shared] attach];
    });
}
