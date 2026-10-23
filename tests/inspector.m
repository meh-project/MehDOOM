#include "canvas.m"
char *NativeInspectorSnapshot(uint64_t handle,const char *path) {
	@autoreleasepool {
		MehCanvasView *view=mehCanvas(handle); if (!view) return "inspector snapshot has no canvas";
		id<MTLTexture> target=mehTestTarget(view,1100,760); if (!target) return "inspector snapshot allocation failed";
		char *error=[view renderTo:target drawable:nil]; if (!error) error=[view wait];
		if (!error) {
			NSBitmapImageRep *bitmap=[[(id)objc_getClass("NSBitmapImageRep") alloc] initWithBitmapDataPlanes:NULL pixelsWide:1100 pixelsHigh:760 bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:4400 bitsPerPixel:32];
			if (!bitmap) { [target release]; return "inspector bitmap allocation failed"; }
			[target getBytes:bitmap.bitmapData bytesPerRow:4400 fromRegion:MTLRegionMake2D(0,0,1100,760) mipmapLevel:0];
			for (int i=0;i<1100*760;i++) { uint8_t *pixel=bitmap.bitmapData+i*4; uint8_t blue=pixel[0]; pixel[0]=pixel[2]; pixel[2]=blue; }
			NSData *png=[bitmap representationUsingType:NSBitmapImageFileTypePNG properties:[(id)objc_getClass("NSDictionary") dictionary]];
			NSString *name=[[[NSString alloc] initWithUTF8String:path] autorelease]; NSError *writeError=nil;
			if (!png || ![png writeToFile:name options:NSDataWritingAtomic error:&writeError]) { error="inspector snapshot write failed"; }
			[bitmap release];
		}
		[target release]; return error;
	}
}
