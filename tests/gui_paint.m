#include "canvas.m"
bool NativePaintPixel(uint64_t h,int64_t x,int64_t y,int64_t r,int64_t g,int64_t b)
{
	@autoreleasepool {
		MehCanvasView *view=mehCanvas(h); if (!view) { return false; }; CGSize size=[view pixelSize]; double scale=[[view window] backingScaleFactor];
		id<MTLTexture> target=mehTestTarget(view,size.width,size.height); BOOL result=target && [view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehTestPixel(target,x*scale,y*scale,r,g,b); [target release]; return result;
	}
}
