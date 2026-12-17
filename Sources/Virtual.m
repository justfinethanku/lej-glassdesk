#import "Virtual.h"

// CGVirtualDisplay isn't part of the public SDK. Resolve it only at runtime.
// Keep the returned object alive for as long as the temporary desktop is needed.
@protocol GDDescriptor
@property(strong) dispatch_queue_t queue;
@property(copy) NSString *name;
@property uint32_t vendorID, productID, serialNum, maxPixelsWide, maxPixelsHigh;
@property CGSize sizeInMillimeters;
@property CGPoint whitePoint, redPrimary, greenPrimary, bluePrimary;
@end
@protocol GDMode
- (instancetype)initWithWidth:(uint32_t)w height:(uint32_t)h refreshRate:(double)hz;
@end
@protocol GDSettings
@property uint32_t hiDPI;
@property(copy) NSArray *modes;
@end
@protocol GDDisplay
- (instancetype)initWithDescriptor:(id)d;
- (bool)applySettings:(id)settings;
@property(readonly) uint32_t displayID;
@end

BOOL GDVirtualSupported(void) {
    Class display = NSClassFromString(@"CGVirtualDisplay");
    return [display instancesRespondToSelector:@selector(initWithDescriptor:)] &&
           [display instancesRespondToSelector:@selector(applySettings:)] &&
           [display instancesRespondToSelector:@selector(displayID)] &&
           [NSClassFromString(@"CGVirtualDisplayMode") instancesRespondToSelector:@selector(initWithWidth:height:refreshRate:)] &&
           NSClassFromString(@"CGVirtualDisplayDescriptor") && NSClassFromString(@"CGVirtualDisplaySettings");
}

NSObject *GDCreateDesktop(uint32_t width, uint32_t height, uint32_t scale, uint32_t *identifier) {
    *identifier = 0;
    if (!GDVirtualSupported() || !width || !height || (scale != 1 && scale != 2)) return nil;
    @try {
        id<GDDescriptor> d = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
        d.queue = dispatch_get_main_queue();
        d.name = @"GlassDesk Workspace";
        d.vendorID = 0x4744;
        d.productID = 1;
        d.serialNum = 14362;
        d.maxPixelsWide = width * scale;
        d.maxPixelsHigh = height * scale;
        d.sizeInMillimeters = CGSizeMake(width * 0.24, height * 0.24);
        d.whitePoint = CGPointMake(.3127,.329);
        d.redPrimary = CGPointMake(.64,.33);
        d.greenPrimary = CGPointMake(.30,.60);
        d.bluePrimary = CGPointMake(.15,.06);
        id<GDMode> mode = [(id<GDMode>)[NSClassFromString(@"CGVirtualDisplayMode") alloc]
                           initWithWidth:width height:height refreshRate:60];
        if (!mode) return nil;
        id<GDSettings> settings = [NSClassFromString(@"CGVirtualDisplaySettings") new];
        settings.hiDPI = scale == 2;
        settings.modes = @[mode];
        id<GDDisplay> display = [(id<GDDisplay>)[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:d];
        if (!display || ![display applySettings:settings]) return nil;
        *identifier = display.displayID;
        return (NSObject *)display;
    } @catch (NSException *exception) {
        return nil;
    }
}
