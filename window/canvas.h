#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>

typedef struct { double width, height, pixelsPerUnit, offsetX, offsetY; } MehCanvasLayout;

API_AVAILABLE(macos(26.0))
@interface MehCanvasView : NSView
- (char *)initialise;
- (char *)begin:(double *)colour;
- (char *)draw:(int64_t)kind values:(double *)values colour:(double *)colour;
- (char *)stage;
- (char *)finishStage:(BOOL)commit;
- (char *)space:(int64_t)space clip:(double *)clip;
- (char *)gradient:(double *)rect axis:(double *)axis radial:(BOOL)radial stops:(meh_list *)positions colours:(meh_list *)colours mode:(int64_t)mode;
- (char *)present;
- (char *)renderTo:(id<MTLTexture>)target drawable:(id<CAMetalDrawable>)drawable;
- (void)shutdown;
- (void)updateResolution;
- (CGSize)pixelSize;
- (BOOL)hasScene;
- (MehCanvasLayout)layoutForWidth:(double)width height:(double)height;
- (NSPoint)scenePoint:(NSPoint)point;
- (char *)setResizeMode:(int64_t)mode;
- (int64_t)resizeMode;
- (char *)upload:(meh_list *)pixels width:(int64_t)width height:(int64_t)height result:(uint64_t *)result;
- (char *)image:(uint64_t)texture values:(double *)values;
- (char *)image:(uint64_t)texture values:(double *)values sampling:(int64_t)sampling;
- (char *)updateTexture:(uint64_t)texture pixels:(meh_list *)pixels;
- (void)closeTexture:(uint64_t)texture;
- (id<MTLTexture>)texture:(uint64_t)texture;
@end
