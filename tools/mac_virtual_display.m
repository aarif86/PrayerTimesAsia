// Store pictures only: gives a GitHub Mac a sharp (2x) main screen, so its app pictures are not blurry.
// Build: clang -fobjc-arc -framework Foundation -framework CoreGraphics tools/mac_virtual_display.m -o vd
// Run:   ./vd 1072 670 &   (points; stays until it is stopped)
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned)w height:(unsigned)h refreshRate:(double)r;
@end
@interface CGVirtualDisplaySettings : NSObject
@property (nonatomic) unsigned hiDPI;
@property (nonatomic, strong) NSArray *modes;
@end
@interface CGVirtualDisplayDescriptor : NSObject
@property (nonatomic, strong) dispatch_queue_t queue;
@property (nonatomic, strong) NSString *name;
@property (nonatomic) unsigned maxPixelsWide, maxPixelsHigh, productID, vendorID, serialNum;
@property (nonatomic) CGSize sizeInMillimeters;
@end
@interface CGVirtualDisplay : NSObject
@property (nonatomic, readonly) CGDirectDisplayID displayID;
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)d;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)s;
@end

int main(int argc, char **argv) {
    @autoreleasepool {
        unsigned w = argc > 1 ? atoi(argv[1]) : 1072, h = argc > 2 ? atoi(argv[2]) : 670;
        CGDirectDisplayID old = CGMainDisplayID();
        CGVirtualDisplayDescriptor *d = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
        d.queue = dispatch_get_main_queue(); d.name = @"Store pictures";
        d.maxPixelsWide = w * 2; d.maxPixelsHigh = h * 2;
        d.sizeInMillimeters = CGSizeMake(w * 0.2, h * 0.2);
        d.productID = 0x1234; d.vendorID = 0x3456; d.serialNum = 1;
        CGVirtualDisplay *v = [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:d];
        CGVirtualDisplaySettings *s = [NSClassFromString(@"CGVirtualDisplaySettings") new];
        s.hiDPI = 1;
        s.modes = @[[[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:w height:h refreshRate:60]];
        BOOL ok = v && [v applySettings:s];
        [NSThread sleepForTimeInterval:3];
        CGDisplayConfigRef c;
        CGBeginDisplayConfiguration(&c);
        CGConfigureDisplayMirrorOfDisplay(c, v.displayID, kCGNullDirectDisplay);
        CGConfigureDisplayOrigin(c, v.displayID, 0, 0);
        CGConfigureDisplayOrigin(c, old, (int32_t)w, 0);
        CGError e = CGCompleteDisplayConfiguration(c, kCGConfigureForSession);
        [NSThread sleepForTimeInterval:2];
        CGDisplayModeRef m = CGDisplayCopyDisplayMode(v.displayID);
        printf("virtual %u ok=%d move=%d main=%u points=%zux%zu pixels=%zux%zu\n", v.displayID, ok, e, CGMainDisplayID(),
               CGDisplayModeGetWidth(m), CGDisplayModeGetHeight(m), CGDisplayModeGetPixelWidth(m), CGDisplayModeGetPixelHeight(m));
        fflush(stdout);
        dispatch_main();
    }
}
