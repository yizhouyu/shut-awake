#import "SAVirtualDisplay.h"

// The private classes, declared the way Chromium's virtual_display_mac_util and DeskPad declare them.
// weak_import: if a future macOS drops a class, references to it are nil instead of failing at launch.
@class CGVirtualDisplay;

__attribute__((weak_import))
@interface CGVirtualDisplayDescriptor : NSObject
@property(retain, nonatomic) dispatch_queue_t queue;
@property(retain, nonatomic) NSString *name;
@property(nonatomic) unsigned int maxPixelsHigh;
@property(nonatomic) unsigned int maxPixelsWide;
@property(nonatomic) CGSize sizeInMillimeters;
@property(nonatomic) unsigned int serialNum;
@property(nonatomic) unsigned int productID;
@property(nonatomic) unsigned int vendorID;
@property(copy, nonatomic) void (^terminationHandler)(id, CGVirtualDisplay *);
@end

__attribute__((weak_import))
@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(NSUInteger)width height:(NSUInteger)height refreshRate:(CGFloat)refreshRate;
@end

__attribute__((weak_import))
@interface CGVirtualDisplaySettings : NSObject
@property(retain, nonatomic) NSArray<CGVirtualDisplayMode *> *modes;
@property(nonatomic) unsigned int hiDPI;
@end

__attribute__((weak_import))
@interface CGVirtualDisplay : NSObject
@property(readonly, nonatomic) CGDirectDisplayID displayID;
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)descriptor;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)settings;
@end

@implementation SAVirtualDisplay {
    CGVirtualDisplay *_display;   // released = display removed
}

+ (BOOL)isAvailable {
    return [CGVirtualDisplay class] && [CGVirtualDisplayDescriptor class] && [CGVirtualDisplaySettings class] && [CGVirtualDisplayMode class]
        && [CGVirtualDisplay instancesRespondToSelector:@selector(initWithDescriptor:)]
        && [CGVirtualDisplay instancesRespondToSelector:@selector(applySettings:)];
}

+ (instancetype)createWithName:(NSString *)name widthPoints:(NSUInteger)w heightPoints:(NSUInteger)h
                      vendorID:(uint32_t)vendor productID:(uint32_t)product {
    if (![self isAvailable] || w == 0 || h == 0) return nil;
    @try {
        CGVirtualDisplayDescriptor *desc = [[CGVirtualDisplayDescriptor alloc] init];
        desc.queue = dispatch_get_main_queue();
        desc.name = name;
        desc.maxPixelsWide = (unsigned int)(w * 2);
        desc.maxPixelsHigh = (unsigned int)(h * 2);
        desc.sizeInMillimeters = CGSizeMake(w * 0.2, h * 0.2);
        desc.vendorID = vendor;
        desc.productID = product;
        desc.serialNum = 1;
        desc.terminationHandler = ^(id a, CGVirtualDisplay *d) { NSLog(@"ShutAwake: virtual display ended"); };

        CGVirtualDisplay *display = [[CGVirtualDisplay alloc] initWithDescriptor:desc];
        if (!display) return nil;
        CGVirtualDisplaySettings *settings = [[CGVirtualDisplaySettings alloc] init];
        settings.hiDPI = 1;
        settings.modes = @[[[CGVirtualDisplayMode alloc] initWithWidth:w height:h refreshRate:60]];
        if (![display applySettings:settings] || display.displayID == 0) return nil;

        SAVirtualDisplay *me = [[SAVirtualDisplay alloc] init];
        me->_display = display;
        return me;
    } @catch (NSException *e) {
        NSLog(@"ShutAwake: virtual display failed: %@", e);
        return nil;
    }
}

- (CGDirectDisplayID)displayID {
    return _display ? _display.displayID : 0;
}

- (void)invalidate {
    _display = nil;
}

@end
