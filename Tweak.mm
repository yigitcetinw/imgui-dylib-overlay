#import <UIKit/UIKit.h>
#import "src/Overlay.h"

__attribute__((constructor))
static void ImGuiOverlayInitialize(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [[OverlayController shared] attach];
    });
}
