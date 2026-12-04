#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface OverlayController : UIViewController
+ (instancetype)shared;
- (void)attach;
@end

NS_ASSUME_NONNULL_END
