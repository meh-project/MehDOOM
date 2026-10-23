// Transparent straight-alpha sRGB rasters. Geometry remains in scene units.
@interface MehTextRaster : NSObject {
@public
	MehTextLayout *layout;
	double colour[4], density, x, y, width, height;
	NSUInteger bytes;
	id<MTLTexture> texture;
}
@end
@implementation MehTextRaster
- (void)dealloc { [layout release]; [texture release]; [super dealloc]; }
@end

static char *mehRasterText(MehTextRaster *raster, id<MTLDevice> device)
{
	CGRect ink=raster->layout->ink;
	if (CGRectIsEmpty(ink)) { return NULL; }
	double density=raster->density;
	if (!isfinite(density) || density<=0) { return "text: invalid pixel density"; }
	double left=floor(ink.origin.x*density)-2, top=floor(ink.origin.y*density)-2;
	double w=ceil(CGRectGetMaxX(ink)*density)+2-left, h=ceil(CGRectGetMaxY(ink)*density)+2-top;
	// Bound both texture dimensions and the CPU bitmap before any conversion or allocation.
	if (!isfinite(left) || !isfinite(top) || !isfinite(w) || !isfinite(h) || w<=0 || h<=0 || w>16384 || h>16384 || w*h>64*1024*1024) { return "text: raster exceeds texture or 256 MiB allocation limits"; }
	NSUInteger width=w,height=h,bytes=width*height*4;
	uint8_t *pixels=calloc(1,bytes);
	if (!pixels) { return "text: bitmap allocation failed"; }
	CGColorSpaceRef space=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
	CGContextRef context=space?CGBitmapContextCreate(pixels,width,height,8,width*4,space,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big):NULL;
	if (space) { CGColorSpaceRelease(space); }
	if (!context) { free(pixels); return "text: bitmap context allocation failed"; }
	raster->x=left/density; raster->y=top/density;
	raster->width=width/density; raster->height=height/density;
	CGContextTranslateCTM(context,-left,height+top);
	CGContextScaleCTM(context,density/mehTextScale,density/mehTextScale);
	CGContextSetTextMatrix(context,CGAffineTransformIdentity);
	CGContextSetRGBFillColor(context,raster->colour[0],raster->colour[1],raster->colour[2],1);
	CGContextSetAlpha(context,raster->colour[3]);
	CGContextSetShouldSmoothFonts(context,false);
	CGContextSetShouldAntialias(context,true);
	const MehTextLine *positions=[raster->layout->positions bytes];
	for (NSUInteger i=0;i<[raster->layout->lines count];i++) {
		CGContextSetTextPosition(context,positions[i].x*mehTextScale,-positions[i].baseline*mehTextScale);
		CTLineDraw((CTLineRef)[raster->layout->lines objectAtIndex:i],context);
	}
	CGContextRelease(context);
	for (NSUInteger i=0;i<bytes;i+=4) {
		unsigned alpha=pixels[i+3];
		if (alpha) { for (int c=0;c<3;c++) { pixels[i+c]=MIN(255,(pixels[i+c]*255+alpha/2)/alpha); } }
	}
	MTLTextureDescriptor *d=[[mehClassMessage("MTLTextureDescriptor","alloc") init] autorelease];
	d.pixelFormat=MTLPixelFormatRGBA8Unorm_sRGB; d.width=width; d.height=height;
	d.storageMode=MTLStorageModeShared; d.usage=MTLTextureUsageShaderRead;
	raster->texture=[device newTextureWithDescriptor:d];
	if (!raster->texture) { free(pixels); return mehMetalError(@"text: texture allocation",nil); }
	[raster->texture replaceRegion:MTLRegionMake2D(0,0,width,height) mipmapLevel:0 withBytes:pixels bytesPerRow:width*4];
	free(pixels); raster->bytes=bytes;
	return NULL;
}
