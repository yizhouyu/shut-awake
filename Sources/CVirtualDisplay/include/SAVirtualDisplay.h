// A thin wrapper around macOS's private CGVirtualDisplay classes (in CoreGraphics since macOS 11; the same
// ones BetterDisplay, DeskPad and Chromium's tests use). Everything is looked up at run time with
// NSClassFromString, so the app still launches if a future macOS drops them; create… then returns nil.
#import <Cocoa/Cocoa.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN

@interface SAVirtualDisplay : NSObject
/// True when the private classes exist on this macOS.
+ (BOOL)isAvailable;
/// Creates an invisible display with one mode (points, HiDPI). nil if unavailable or macOS refused.
/// The display exists as long as this object (and this process) lives.
+ (nullable instancetype)createWithName:(NSString *)name widthPoints:(NSUInteger)w heightPoints:(NSUInteger)h
                               vendorID:(uint32_t)vendor productID:(uint32_t)product;
@property (nonatomic, readonly) CGDirectDisplayID displayID;
/// Removes the display now (it also goes away when the object is released or the process exits).
- (void)invalidate;
@end

NS_ASSUME_NONNULL_END
