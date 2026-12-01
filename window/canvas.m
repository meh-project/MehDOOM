// Included by window.m so the application and renderer share the native ABI.
#include <math.h>
#include <float.h>
#include <simd/simd.h>

static char mehCanvasError[2048];
static char *mehMetalError(NSString *operation, NSError *error)
{
	snprintf(mehCanvasError, sizeof(mehCanvasError), "%s: %s", [operation UTF8String],
		error == nil ? "GPU allocation failed" : [[error localizedDescription] UTF8String]);
	NSLog(@"%s", mehCanvasError);
	return mehCanvasError;
}

static BOOL mehFinite(const double *values, size_t count)
{
	for (size_t i = 0; i < count; i++) { if (!isfinite(values[i])) { return NO; } }
	return YES;
}

static BOOL mehColour(const double *c)
{
	return mehFinite(c, 4) && c[0] >= 0 && c[0] <= 1 && c[1] >= 0 && c[1] <= 1 &&
		c[2] >= 0 && c[2] <= 1 && c[3] >= 0 && c[3] <= 1;
}

static double mehLinear(double c)
{
	return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4);
}

typedef struct { double x, y, u, v; } MehPoint;
typedef struct { vector_float2 position, uv; vector_float4 colour; } MehVertex;

#include "text.m"
#include "text_raster.m"
#include "composite.m"
#include "gradient.m"

@interface MehCanvasCommand : NSObject {
@public
	int64_t kind;
	double values[7], colour[4];
	id<MTLTexture> texture;
	MehTextLayout *text;
	int64_t compositing;
	BOOL tintColourGlyphs;
	int64_t sampling;
	NSData *gradient;
}
@end
@implementation MehCanvasCommand
- (void)dealloc { [gradient release]; [texture release]; [text release]; [super dealloc]; }
@end

@interface MehCanvasFeedback : NSObject {
@public
	NSError *error;
}
@end
@implementation MehCanvasFeedback
- (void)dealloc { [error release]; [super dealloc]; }
@end

// Clip in double precision before conversion to GPU floats, including UVs.
static void mehTriangle(NSMutableData *data, MehPoint a, MehPoint b, MehPoint c,
	double height, const double *colour)
{
	MehPoint input[12] = {a, b, c}, output[12];
	size_t count = 3;
	for (int edge = 0; edge < 4; edge++) {
		size_t n = 0;
		for (size_t i = 0; i < count; i++) {
			MehPoint p = input[i], q = input[(i + 1) % count];
			double dp = edge == 0 ? p.x : edge == 1 ? 1 - p.x : edge == 2 ? p.y : height - p.y;
			double dq = edge == 0 ? q.x : edge == 1 ? 1 - q.x : edge == 2 ? q.y : height - q.y;
			if (dp >= 0) { output[n++] = p; }
			if ((dp >= 0) != (dq >= 0)) {
				double t = dp / (dp - dq);
				output[n++] = (MehPoint){p.x + (q.x-p.x)*t, p.y + (q.y-p.y)*t,
					p.u + (q.u-p.u)*t, p.v + (q.v-p.v)*t};
			}
		}
		count = n;
		memcpy(input, output, n * sizeof(MehPoint));
		if (count < 3) { return; }
	}
	for (size_t i = 1; i + 1 < count; i++) {
		MehPoint points[] = {input[0], input[i], input[i+1]};
		MehVertex vertices[3];
		for (int j = 0; j < 3; j++) {
			vertices[j] = (MehVertex){ {(float)(points[j].x*2-1), (float)(1-points[j].y*2/height)},
				{points[j].u, points[j].v}, {mehLinear(colour[0]), mehLinear(colour[1]), mehLinear(colour[2]), colour[3]} };
		}
		[data appendBytes:vertices length:sizeof(vertices)];
	}
}

static MehPoint mehPoint(double x, double y) { return (MehPoint){x,y,0,0}; }
static void mehQuad(NSMutableData *data, MehPoint a, MehPoint b, MehPoint c, MehPoint d,
	double height, const double *colour)
{
	mehTriangle(data,a,b,c,height,colour);
	mehTriangle(data,a,c,d,height,colour);
}

static void mehLine(NSMutableData *data, MehPoint a, MehPoint b, double thickness,
	double height, const double *colour)
{
	double length = hypot(b.x-a.x,b.y-a.y);
	if (length == 0) { return; }
	double nx = -(b.y-a.y)/length*thickness/2, ny = (b.x-a.x)/length*thickness/2;
	mehQuad(data,mehPoint(a.x+nx,a.y+ny),mehPoint(b.x+nx,b.y+ny),
		mehPoint(b.x-nx,b.y-ny),mehPoint(a.x-nx,a.y-ny),height,colour);
}

static void mehStrokeTriangle(NSMutableData *data, MehPoint a, MehPoint b, MehPoint c,
	double thickness, double height, const double *colour)
{
	MehPoint points[]={a,b,c}, outer[3], inner[3];
	double area=(b.x-a.x)*(c.y-a.y)-(b.y-a.y)*(c.x-a.x);
	double direction=area>0?1:-1, perimeter=0, half=thickness/2;
	for (int i=0;i<3;i++) {
		MehPoint previous=points[(i+2)%3], current=points[i], next=points[(i+1)%3];
		double l1=hypot(current.x-previous.x,current.y-previous.y), l2=hypot(next.x-current.x,next.y-current.y);
		perimeter+=l2;
		double n1x=direction*(previous.y-current.y)/l1, n1y=direction*(current.x-previous.x)/l1;
		double n2x=direction*(current.y-next.y)/l2, n2y=direction*(next.x-current.x)/l2;
		double denominator=1+n1x*n2x+n1y*n2y;
		// The determinant form avoids cancellation at very acute corners.
		if (denominator<1e-12) {
			double cross=n1x*n2y-n1y*n2x;
			double dx=half*(n2y-n1y)/cross, dy=half*(n1x-n2x)/cross;
			inner[i]=mehPoint(current.x+dx,current.y+dy); outer[i]=mehPoint(current.x-dx,current.y-dy);
		} else {
			double dx=half*(n1x+n2x)/denominator, dy=half*(n1y+n2y)/denominator;
			inner[i]=mehPoint(current.x+dx,current.y+dy); outer[i]=mehPoint(current.x-dx,current.y-dy);
		}
	}
	if (half>=fabs(area)/perimeter) { mehTriangle(data,outer[0],outer[1],outer[2],height,colour); }
	else { for (int i=0;i<3;i++) { int j=(i+1)%3; mehQuad(data,outer[i],outer[j],inner[j],inner[i],height,colour); } }
}

static void mehTessellate(MehCanvasCommand *cmd, NSMutableData *data, double width, double height, double pixelWidth)
{
	double normalised[7];
	for (int i=0;i<7;i++) { normalised[i]=cmd->values[i]/width; }
	double *v = normalised, *c = cmd->colour;
	MehPoint a = mehPoint(v[0],v[1]), b = mehPoint(v[2],v[3]), d = mehPoint(v[4],v[5]);
	switch (cmd->kind) {
		case 1: mehLine(data,a,b,v[6],height,c); break;
		case 2:
		case 8:
			mehQuad(data,(MehPoint){v[0],v[1],0,0},(MehPoint){v[0]+v[2],v[1],1,0},
				(MehPoint){v[0]+v[2],v[1]+v[3],1,1},(MehPoint){v[0],v[1]+v[3],0,1},height,c); break;
		case 3: {
			double t = v[6]/2, l=v[0]-t, r=v[0]+v[2]+t, top=v[1]-t, bottom=v[1]+v[3]+t;
			double il=v[0]+t, ir=v[0]+v[2]-t, it=v[1]+t, ib=v[1]+v[3]-t;
			if (il >= ir || it >= ib) {
				mehQuad(data,mehPoint(l,top),mehPoint(r,top),mehPoint(r,bottom),mehPoint(l,bottom),height,c);
			} else {
				MehPoint outer[] = {mehPoint(l,top),mehPoint(r,top),mehPoint(r,bottom),mehPoint(l,bottom)};
				MehPoint inner[] = {mehPoint(il,it),mehPoint(ir,it),mehPoint(ir,ib),mehPoint(il,ib)};
				for (int i=0;i<4;i++) { int j=(i+1)%4; mehQuad(data,outer[i],outer[j],inner[j],inner[i],height,c); }
			}
			break;
		}
		case 4:
		case 5: {
			double outer=v[2]+(cmd->kind==5?v[6]/2:0), inner=cmd->kind==5?fmax(0,v[2]-v[6]/2):0;
			int segments=(int)fmin(4096,fmax(32,ceil(M_PI*sqrt(outer*pixelWidth*2))));
			for (int i=0;i<segments;i++) {
				double p=2*M_PI*i/segments,q=2*M_PI*(i+1)/segments;
				MehPoint p1=mehPoint(a.x+outer*cos(p),a.y+outer*sin(p)), p2=mehPoint(a.x+outer*cos(q),a.y+outer*sin(q));
				if (inner==0) { mehTriangle(data,a,p1,p2,height,c); }
				else { mehQuad(data,p1,p2,mehPoint(a.x+inner*cos(q),a.y+inner*sin(q)),mehPoint(a.x+inner*cos(p),a.y+inner*sin(p)),height,c); }
			}
			break;
		}
		case 6:
		case 7:
			if ((b.x-a.x)*(d.y-a.y)-(b.y-a.y)*(d.x-a.x)==0) { break; }
			if (cmd->kind==6) { mehTriangle(data,a,b,d,height,c); }
			else { mehStrokeTriangle(data,a,b,d,v[6],height,c); }
			break;
	}
}

#include "sprite.m"

@implementation MehCanvasView {
	id<MTLDevice> _device;
	id<MTL4Compiler> _compiler;
	id<MTL4CommandQueue> _queue;
	id<MTL4CommandBuffer> _buffer;
	id<MTL4CommandAllocator> _allocator;
	id<MTL4ArgumentTable> _arguments;
	id<MTLResidencySet> _residency;
	id<MTLSharedEvent> _completion;
	id<MTLRenderPipelineState> _plainPipeline, _imagePipeline, _spritePipeline;
	id<MTLRenderPipelineState> _imageModes[MehCompositeCount], _spriteModes[MehCompositeCount], _gradientModes[MehCompositeCount], _plainModes[MehCompositeCount];
	id<MTLLibrary> _library;
	id<MTLSamplerState> _sampler, _nearestSampler;
	NSMutableArray *_pending, *_scene, *_flightResources, *_savedPending;
	NSMutableDictionary *_textures;
	NSMutableArray *_textCache;
	NSUInteger _textCacheBytes, _textUploads;
	double _clear[4], _pendingClear[4];
	uint64_t _serial, _nextTexture;
	NSUInteger _samples, _instanceCapacity, _spriteDrawCalls, _instanceGrowths;
	id<MTLBuffer> _instanceBuffer;
	BOOL _open, _stopped, _hasScene;
	int64_t _resizeMode;
	double _referenceWidth, _referenceHeight;
	MehCanvasFeedback *_feedback;
}

- (BOOL)isFlipped { return YES; }
- (BOOL)acceptsFirstResponder { return YES; }
// The event loop delivers these keys to Meh after native dispatch. Consuming
// them here keeps AppKit from treating canvas controls as unhandled commands.
- (void)keyDown:(NSEvent *)event { (void)event; }
- (void)keyUp:(NSEvent *)event { (void)event; }
- (void)flagsChanged:(NSEvent *)event { (void)event; }
- (BOOL)wantsUpdateLayer { return YES; }
- (CALayer *)makeBackingLayer { return mehClassMessage("CAMetalLayer", "layer"); }

- (char *)initialise
{
	_referenceWidth=[self bounds].size.width;
	_referenceHeight=[self bounds].size.height;
	if (_referenceWidth<=0 || _referenceHeight<=0) { return "canvas: positive initial dimensions are required"; }
	_device = MTLCreateSystemDefaultDevice();
	if (_device == nil || ![_device supportsFamily:MTLGPUFamilyMetal4]) { return "canvas: a Metal 4 GPU is required"; }
	NSError *error = nil;
	_compiler = [_device newCompilerWithDescriptor:[[mehClassMessage("MTL4CompilerDescriptor","alloc") init] autorelease] error:&error];
	_queue = [_device newMTL4CommandQueue];
	_buffer = [_device newCommandBuffer];
	_allocator = [_device newCommandAllocator];
	_completion = [_device newSharedEvent];
	MTL4ArgumentTableDescriptor *args = [[mehClassMessage("MTL4ArgumentTableDescriptor","alloc") init] autorelease];
	args.maxBufferBindCount=2; args.maxTextureBindCount=1; args.maxSamplerStateBindCount=1;
	_arguments = [_device newArgumentTableWithDescriptor:args error:&error];
	MTLResidencySetDescriptor *res = [[mehClassMessage("MTLResidencySetDescriptor","alloc") init] autorelease];
	res.initialCapacity=16;
	_residency = [_device newResidencySetWithDescriptor:res error:&error];
	if (!_compiler || !_queue || !_buffer || !_allocator || !_completion || !_arguments || !_residency) { return mehMetalError(@"canvas: initialisation",error); }
	[_queue addResidencySet:_residency];
	_samples = [_device supportsTextureSampleCount:4] ? 4 : 1;
	MTL4LibraryDescriptor *libDesc = [[mehClassMessage("MTL4LibraryDescriptor","alloc") init] autorelease];
	libDesc.source = @"#include <metal_stdlib>\nusing namespace metal;\n"
		"struct V { float2 p; float2 uv; float4 c; }; struct O { float4 p [[position]]; float2 uv; float4 c; float4 bounds [[flat]]; };\n"
		"vertex O canvasVertex(uint i [[vertex_id]], const device V *v [[buffer(0)]]) { return {float4(v[i].p,0,1),v[i].uv,v[i].c,float4(0,0,1,1)}; }\n"
		"struct S { float4 x; float4 y; float4 uv; float4 c; float4 bounds; };\n"
		"vertex O spriteVertex(uint i [[vertex_id]], uint n [[instance_id]], const device S *s [[buffer(0)]]) {\n"
		"const float2 corners[6]={float2(0,0),float2(1,0),float2(1,1),float2(0,0),float2(1,1),float2(0,1)}; float2 q=corners[i]; S v=s[n];\n"
		"return {float4(dot(v.x.xyz,float3(q,1)),dot(v.y.xyz,float3(q,1)),0,1),v.uv.xy+q*v.uv.zw,v.c,v.bounds}; }\n"
		"fragment float4 canvasPlain(O o [[stage_in]]) { return float4(o.c.rgb*o.c.a,o.c.a); }\n"
		"fragment float4 canvasImageFragment(O o [[stage_in]], texture2d<float> t [[texture(0)]], sampler s [[sampler(0)]]) { float4 c=t.sample(s,clamp(o.uv,o.bounds.xy,o.bounds.zw))*o.c; return float4(c.rgb*c.a,c.a); }\n";
	libDesc.source=[libDesc.source stringByAppendingString:@"struct G { float4 axis; float4 colours[64]; float4 offsets[64]; uint count; uint radial; uint2 padding; };\n"
		"fragment float4 canvasGradient(O o [[stage_in]], constant G &g [[buffer(1)]]) {\n"
		"float2 d=g.axis.zw; float t=g.radial?length((o.uv-g.axis.xy)/d):dot(o.uv-g.axis.xy,d)/dot(d,d);\n"
		"float4 c=g.colours[0]; for(uint i=1;i<g.count;i++){ float a=g.offsets[i-1].x,b=g.offsets[i].x; if(t>=b){c=g.colours[i];continue;} if(t>=a){c=mix(g.colours[i-1],g.colours[i],clamp((t-a)/(b-a),0.0f,1.0f));} break; }\n"
		"return float4(c.rgb*c.a,c.a); }\n"];
	id<MTLLibrary> library = [_compiler newLibraryWithDescriptor:libDesc error:&error];
	if (!library) { return mehMetalError(@"canvas: shader compilation",error); }
	_library=library;
	for (int i=0;i<3;i++) {
		id<MTLRenderPipelineState> pipeline=mehCanvasPipeline(_compiler,library,_samples,i,0,&error);
		if (i==0) { _plainPipeline=pipeline; } else if (i==1) { _imagePipeline=pipeline; } else { _spritePipeline=pipeline; }
	}
	if (!_plainPipeline || !_imagePipeline || !_spritePipeline) { return mehMetalError(@"canvas: pipeline compilation",error); }
	MTLSamplerDescriptor *sampler=[[mehClassMessage("MTLSamplerDescriptor","alloc") init] autorelease];
	sampler.minFilter=MTLSamplerMinMagFilterLinear; sampler.magFilter=MTLSamplerMinMagFilterLinear;
	sampler.sAddressMode=MTLSamplerAddressModeClampToEdge; sampler.tAddressMode=MTLSamplerAddressModeClampToEdge;
	_sampler=[_device newSamplerStateWithDescriptor:sampler];
	if (!_sampler) { return mehMetalError(@"canvas: sampler allocation",nil); }
	sampler.minFilter=MTLSamplerMinMagFilterNearest; sampler.magFilter=MTLSamplerMinMagFilterNearest;
	_nearestSampler=[_device newSamplerStateWithDescriptor:sampler];
	if (!_nearestSampler) { return mehMetalError(@"canvas: nearest sampler allocation",nil); }
	_pending=[mehClassMessage("NSMutableArray","alloc") init];
	_scene=[mehClassMessage("NSMutableArray","alloc") init];
	_flightResources=[mehClassMessage("NSMutableArray","alloc") init];
	_textures=[mehClassMessage("NSMutableDictionary","alloc") init];
	_textCache=[mehClassMessage("NSMutableArray","alloc") init];
	_nextTexture=1;
	_feedback=[mehClassMessage("MehCanvasFeedback","alloc") init];
	[self setWantsLayer:YES];
	[self setLayerContentsRedrawPolicy:NSViewLayerContentsRedrawDuringViewResize];
	[self setLayerContentsPlacement:NSViewLayerContentsPlacementScaleProportionallyToFit];
	CAMetalLayer *layer=(CAMetalLayer *)[self layer];
	layer.device=_device; layer.pixelFormat=MTLPixelFormatBGRA8Unorm_sRGB;
	[_queue addResidencySet:layer.residencySet];
	layer.framebufferOnly=YES; layer.opaque=YES;
	CGColorSpaceRef space=CGColorSpaceCreateWithName(kCGColorSpaceSRGB); layer.colorspace=space; CGColorSpaceRelease(space);
	return NULL;
}

- (MehCanvasLayout)layoutForWidth:(double)width height:(double)height
{
	MehCanvasLayout layout={0};
	double aspect=_referenceHeight/_referenceWidth;
	if (_resizeMode==0) {
		layout.width=1; layout.height=aspect;
		layout.pixelsPerUnit=fmax(0,fmin(width,height/aspect));
		layout.offsetX=(width-layout.pixelsPerUnit)/2;
		layout.offsetY=(height-layout.pixelsPerUnit*aspect)/2;
	} else {
		layout.pixelsPerUnit=_referenceWidth*[[self window] backingScaleFactor];
		if (layout.pixelsPerUnit>0) {
			layout.width=width/layout.pixelsPerUnit;
			layout.height=height/layout.pixelsPerUnit;
		}
	}
	return layout;
}
- (NSPoint)scenePoint:(NSPoint)point
{
	double backing=[[self window] backingScaleFactor];
	CGSize pixels=[self pixelSize];
	MehCanvasLayout layout=[self layoutForWidth:pixels.width height:pixels.height];
	if (layout.pixelsPerUnit<=0) { return NSZeroPoint; }
	return NSMakePoint((point.x*backing-layout.offsetX)/layout.pixelsPerUnit,
		(point.y*backing-layout.offsetY)/layout.pixelsPerUnit);
}
- (char *)setResizeMode:(int64_t)mode
{
	if (mode!=0 && mode!=1) { return "canvas: invalid resize mode"; }
	if (_resizeMode!=mode) {
		_resizeMode=mode;
		[self setLayerContentsPlacement:mode==1?NSViewLayerContentsPlacementTopLeft:NSViewLayerContentsPlacementScaleProportionallyToFit];
		[self setNeedsDisplay:YES];
	}
	return NULL;
}
- (int64_t)resizeMode { return _resizeMode; }

- (CGSize)pixelSize
{
	NSRect pixels=[self convertRectToBacking:[self bounds]];
	return CGSizeMake(fmax(0,round(pixels.size.width)),fmax(0,round(pixels.size.height)));
}
- (void)updateResolution
{
	CAMetalLayer *layer=(CAMetalLayer *)[self layer];
	layer.contentsScale=[[self window] backingScaleFactor];
	layer.drawableSize=[self pixelSize];
	mehRefreshFrames(mehWindowState);
}
- (void)setFrameSize:(NSSize)size
{
	[super setFrameSize:size];
	[self updateResolution];
	[self setNeedsDisplay:YES];
	if ([self inLiveResize]) { [self updateLayer]; }
	if (_open) { mehNotifyViewport(self); }
}
- (void)viewDidChangeBackingProperties { [super viewDidChangeBackingProperties]; [self updateResolution]; [self setNeedsDisplay:YES]; if (_open) { mehNotifyViewport(self); } }
- (void)viewDidMoveToWindow { [super viewDidMoveToWindow]; [self updateResolution]; }
- (void)updateLayer { if (!_stopped && _hasScene) { char *e=[self redraw]; if (e) { NSLog(@"%s",e); } } }

- (char *)wait
{
	if (_serial && ![_completion waitUntilSignaledValue:_serial timeoutMS:5000]) {
		return "canvas: GPU completion timed out after five seconds; resources remain retained";
	}
	[_flightResources removeAllObjects];
	[_residency removeAllAllocations]; [_residency commit];
	@synchronized(_feedback) {
		if (_feedback->error) {
			char *e=mehMetalError(@"canvas: GPU submission",_feedback->error);
			[_feedback->error release]; _feedback->error=nil; return e;
		}
	}
	return NULL;
}

- (char *)renderTo:(id<MTLTexture>)target drawable:(id<CAMetalDrawable>)drawable
{
	char *failure=[self wait]; if (failure) { return failure; }
	NSMutableData *vertices=[mehClassMessage("NSMutableData","data") retain];
	NSMutableData *instances=mehClassMessage("NSMutableData","data");
	_spriteDrawCalls=0;
	NSMutableArray *batches=mehClassMessage("NSMutableArray","array");
	MehCanvasLayout layout=[self layoutForWidth:target.width height:target.height];
	MehCanvasLayout sceneLayout=layout;
	NSValue *viewport=[(id)objc_getClass("NSValue") valueWithBytes:&layout objCType:@encode(MehCanvasLayout)];
	NSRect clip=NSMakeRect(0,0,target.width,target.height);
	NSValue *clipValue=[(id)objc_getClass("NSValue") valueWithRect:clip];
	double height=layout.height/layout.width;
	for (MehCanvasCommand *cmd in _scene) {
		if ([cmd isKindOfClass:objc_getClass("MehCanvasCommand")] && cmd->kind==10) {
			layout=sceneLayout;
			if (cmd->values[0]==1) {
				double scale=[[self window] backingScaleFactor];
				layout=(MehCanvasLayout){target.width/scale,target.height/scale,scale,0,0};
			}
			height=layout.height/layout.width;
			viewport=[(id)objc_getClass("NSValue") valueWithBytes:&layout objCType:@encode(MehCanvasLayout)];
			clip=NSMakeRect(layout.offsetX,layout.offsetY,layout.width*layout.pixelsPerUnit,layout.height*layout.pixelsPerUnit);
			if (cmd->values[3]>=0) {
				NSRect local=NSMakeRect(layout.offsetX+cmd->values[1]*layout.pixelsPerUnit,layout.offsetY+cmd->values[2]*layout.pixelsPerUnit,
					cmd->values[3]*layout.pixelsPerUnit,cmd->values[4]*layout.pixelsPerUnit);
				clip=NSIntersectionRect(clip,local);
			}
			clip=NSIntersectionRect(clip,NSMakeRect(0,0,target.width,target.height));
			clipValue=[(id)objc_getClass("NSValue") valueWithRect:clip];
			continue;
		}
		if ([cmd isKindOfClass:objc_getClass("MehSpriteSnapshot")]) {
			MehSpriteSnapshot *snapshot=(MehSpriteSnapshot *)cmd;
			const MehSpriteRecord *records=[snapshot->records bytes];
			NSUInteger total=[snapshot->records length]/sizeof(MehSpriteRecord);
			// Runs are defined before culling: an offscreen different texture still separates runs.
			for (NSUInteger i=0;i<total;) {
				NSUInteger end=i+1;
				while (end<total && records[end].texture==records[i].texture && records[end].compositing==records[i].compositing) { end++; }
				NSUInteger start=[instances length]/sizeof(MehSpriteInstance);
				for (NSUInteger j=i;j<end;j++) {
					MehSpriteInstance instance;
					if (mehSpriteInstance(&records[j],layout.width,layout.height,&instance)) { [instances appendBytes:&instance length:sizeof(instance)]; }
				}
				NSUInteger count=[instances length]/sizeof(MehSpriteInstance)-start;
				if (count) {
					NSMutableDictionary *batch=mehClassMessage("NSMutableDictionary","dictionary");
					[batch setObject:mehNumber(start) forKey:@"start"]; [batch setObject:mehNumber(count) forKey:@"count"];
					[batch setObject:records[i].texture forKey:@"texture"]; [batch setObject:mehNumber(1) forKey:@"sprite"];
					[batch setObject:mehNumber(records[i].compositing) forKey:@"mode"];
					[batch setObject:viewport forKey:@"viewport"]; [batch setObject:clipValue forKey:@"clip"]; [batches addObject:batch];
				}
				i=end;
			}
			continue;
		}
		NSUInteger start=[vertices length]/sizeof(MehVertex);
		MehCanvasCommand *geometry=cmd;
		if (cmd->text) {
			MehTextRaster *raster=nil;
			double white[]={1,1,1,1};
			char *e=[self raster:cmd->text colour:cmd->tintColourGlyphs?white:cmd->colour density:layout.pixelsPerUnit result:&raster];
			if (e) { [vertices release]; return e; }
			if (!raster->texture) { continue; }
			geometry=[[[MehCanvasCommand alloc] init] autorelease];
			geometry->kind=8; geometry->texture=[raster->texture retain];
			geometry->values[0]=cmd->values[0]+raster->x; geometry->values[1]=cmd->values[1]+raster->y;
			geometry->values[2]=raster->width; geometry->values[3]=raster->height;
			for (int i=0;i<4;i++) { geometry->colour[i]=cmd->tintColourGlyphs?cmd->colour[i]:1; }
		}
		mehTessellate(geometry,vertices,layout.width,height,layout.width*layout.pixelsPerUnit);
		NSUInteger count=[vertices length]/sizeof(MehVertex)-start;
		if (!count) { continue; }
		// Merge adjacent geometry sharing a texture without changing submission order.
		NSMutableDictionary *last=[batches lastObject];
		id texture=geometry->texture ?: mehClassMessage("NSNull","null");
		if (!cmd->gradient && last && ![last objectForKey:@"gradient"] && [[last objectForKey:@"viewport"] isEqual:viewport] && [[last objectForKey:@"clip"] isEqual:clipValue] && ![last objectForKey:@"sprite"] && [last objectForKey:@"texture"]==texture && [[last objectForKey:@"mode"] longLongValue]==cmd->compositing && [[last objectForKey:@"sampling"] longLongValue]==cmd->sampling) {
			[last setObject:mehNumber([[last objectForKey:@"count"] unsignedLongLongValue]+count) forKey:@"count"];
		} else {
			NSMutableDictionary *batch=mehClassMessage("NSMutableDictionary","dictionary");
			[batch setObject:mehNumber(start) forKey:@"start"]; [batch setObject:mehNumber(count) forKey:@"count"];
			[batch setObject:texture forKey:@"texture"]; if (cmd->gradient) { [batch setObject:cmd->gradient forKey:@"gradient"]; } [batch setObject:viewport forKey:@"viewport"]; [batch setObject:clipValue forKey:@"clip"]; [batches addObject:batch];
			[batch setObject:mehNumber(cmd->compositing) forKey:@"mode"];
			[batch setObject:mehNumber(cmd->sampling) forKey:@"sampling"];
		}
	}
	// Compile mode pipelines before starting any GPU submission.
	for (NSDictionary *batch in batches) {
		int64_t mode=[[batch objectForKey:@"mode"] longLongValue];
		BOOL gradient=[batch objectForKey:@"gradient"]!=nil;
		if (!mode && !gradient) { continue; }
		BOOL sprite=[batch objectForKey:@"sprite"]!=nil;
		BOOL image=[batch objectForKey:@"texture"]!=mehClassMessage("NSNull","null");
		id<MTLRenderPipelineState> *slot=gradient?&_gradientModes[mode]:sprite?&_spriteModes[mode]:image?&_imageModes[mode]:&_plainModes[mode];
		if (!*slot) {
			NSError *error=nil;
			*slot=mehCanvasPipeline(_compiler,_library,_samples,gradient?3:sprite?2:image?1:0,mode,&error);
			if (!*slot) { [vertices release]; return mehMetalError(@"canvas: compositing pipeline",error); }
		}
	}
	for (NSMutableDictionary *batch in batches) {
		NSData *gradient=[batch objectForKey:@"gradient"];
		if (!gradient) { continue; }
		id<MTLBuffer> uniform=[_device newBufferWithBytes:[gradient bytes] length:[gradient length] options:MTLResourceStorageModeShared];
		if (!uniform) { [vertices release]; return mehMetalError(@"canvas: gradient allocation",nil); }
		[batch setObject:uniform forKey:@"uniform"]; [uniform release];
	}
	id<MTLBuffer> vertexBuffer=nil;
	if ([vertices length]) { vertexBuffer=[_device newBufferWithBytes:[vertices bytes] length:[vertices length] options:MTLResourceStorageModeShared]; }
	NSUInteger vertexBytes=[vertices length]; [vertices release];
	if (vertexBytes && !vertexBuffer) { return mehMetalError(@"canvas: vertex allocation",nil); }
	NSUInteger needed=[instances length];
	if (needed>_instanceCapacity) {
		NSUInteger capacity=_instanceCapacity?:4096;
		while (capacity<needed) { if (capacity>NSUIntegerMax/2) { [vertexBuffer release]; return "sprite: instance capacity overflow"; } capacity*=2; }
		id<MTLBuffer> grown=[_device newBufferWithLength:capacity options:MTLResourceStorageModeShared];
		if (!grown) { [vertexBuffer release]; return mehMetalError(@"sprite: instance allocation",nil); }
		[_instanceBuffer release]; _instanceBuffer=grown; _instanceCapacity=capacity; _instanceGrowths++;
	}
	if (needed) { memcpy([_instanceBuffer contents],[instances bytes],needed); }

	MTLTextureDescriptor *msDesc=[[mehClassMessage("MTLTextureDescriptor","alloc") init] autorelease];
	msDesc.textureType=MTLTextureType2DMultisample; msDesc.pixelFormat=target.pixelFormat;
	msDesc.width=target.width; msDesc.height=target.height; msDesc.sampleCount=_samples;
	msDesc.storageMode=MTLStorageModePrivate; msDesc.usage=MTLTextureUsageRenderTarget;
	id<MTLTexture> ms=_samples==1?nil:[_device newTextureWithDescriptor:msDesc];
	if (_samples>1 && !ms) { [vertexBuffer release]; return mehMetalError(@"canvas: multisample allocation",nil); }
	[_flightResources addObject:target]; [_residency addAllocation:target];
	if (drawable) { [_flightResources addObject:drawable]; }
	if (vertexBuffer) { [_flightResources addObject:vertexBuffer]; [_residency addAllocation:vertexBuffer]; }
	if (needed) { [_flightResources addObject:_instanceBuffer]; [_residency addAllocation:_instanceBuffer]; }
	if (ms) { [_flightResources addObject:ms]; [_residency addAllocation:ms]; }
	for (NSDictionary *batch in batches) {
		id uniform=[batch objectForKey:@"uniform"]; if (uniform) { [_flightResources addObject:uniform]; [_residency addAllocation:uniform]; }
		id texture=[batch objectForKey:@"texture"];
		if (texture!=mehClassMessage("NSNull","null")) { [_flightResources addObject:texture]; [_residency addAllocation:texture]; }
	}
	[_residency commit];
	[_allocator reset]; [_buffer beginCommandBufferWithAllocator:_allocator];
	MTL4RenderPassDescriptor *pass=[[mehClassMessage("MTL4RenderPassDescriptor","alloc") init] autorelease];
	pass.colorAttachments[0].texture=ms ?: target;
	pass.colorAttachments[0].loadAction=MTLLoadActionClear;
	pass.colorAttachments[0].clearColor=MTLClearColorMake(mehLinear(_clear[0])*_clear[3],mehLinear(_clear[1])*_clear[3],mehLinear(_clear[2])*_clear[3],_clear[3]);
	pass.colorAttachments[0].storeAction=ms?MTLStoreActionMultisampleResolve:MTLStoreActionStore;
	pass.colorAttachments[0].resolveTexture=ms?target:nil;
	id<MTL4RenderCommandEncoder> encoder=[_buffer renderCommandEncoderWithDescriptor:pass];
	if (!encoder) { [_buffer endCommandBuffer]; [vertexBuffer release]; [ms release]; return mehMetalError(@"canvas: render encoder",nil); }
	[encoder setViewport:(MTLViewport){layout.offsetX,layout.offsetY,layout.width*layout.pixelsPerUnit,layout.height*layout.pixelsPerUnit,0,1}];
	if (vertexBuffer) { [_arguments setAddress:vertexBuffer.gpuAddress atIndex:0]; }
	[_arguments setSamplerState:_sampler.gpuResourceID atIndex:0];
	for (NSDictionary *batch in batches) {
		MehCanvasLayout batchLayout; [[batch objectForKey:@"viewport"] getValue:&batchLayout];
		NSRect rect=[[batch objectForKey:@"clip"] rectValue];
		if (NSIsEmptyRect(rect)) { continue; }
		[encoder setViewport:(MTLViewport){batchLayout.offsetX,batchLayout.offsetY,batchLayout.width*batchLayout.pixelsPerUnit,batchLayout.height*batchLayout.pixelsPerUnit,0,1}];
		NSUInteger sx=floor(rect.origin.x), sy=floor(rect.origin.y);
		[encoder setScissorRect:(MTLScissorRect){sx,sy,MIN(target.width, (NSUInteger)ceil(NSMaxX(rect)))-sx,MIN(target.height, (NSUInteger)ceil(NSMaxY(rect)))-sy}];
		id texture=[batch objectForKey:@"texture"];
		BOOL image=texture!=mehClassMessage("NSNull","null");
		BOOL sprite=[batch objectForKey:@"sprite"]!=nil;
		int64_t mode=[[batch objectForKey:@"mode"] longLongValue];
		BOOL gradient=[batch objectForKey:@"uniform"]!=nil;
		if (gradient) { [_arguments setAddress:[[batch objectForKey:@"uniform"] gpuAddress] atIndex:1]; }
		[encoder setRenderPipelineState:gradient?_gradientModes[mode]:sprite?(mode?_spriteModes[mode]:_spritePipeline):image?(mode?_imageModes[mode]:_imagePipeline):(mode?_plainModes[mode]:_plainPipeline)];
		NSUInteger start=[[batch objectForKey:@"start"] unsignedLongLongValue];
		NSUInteger count=[[batch objectForKey:@"count"] unsignedLongLongValue];
		[_arguments setAddress:sprite?_instanceBuffer.gpuAddress+start*sizeof(MehSpriteInstance):vertexBuffer.gpuAddress atIndex:0];

		if (image) { [_arguments setTexture:[texture gpuResourceID] atIndex:0]; }
		[_arguments setSamplerState:([[batch objectForKey:@"sampling"] longLongValue]==1?_nearestSampler:_sampler).gpuResourceID atIndex:0];
		[encoder setArgumentTable:_arguments atStages:MTLRenderStageVertex|MTLRenderStageFragment];
		if (sprite) {
			[encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6 instanceCount:count]; _spriteDrawCalls++;
		} else { [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:start vertexCount:count]; }

	}
	[encoder endEncoding]; [_buffer endCommandBuffer];
	if (drawable) { [_queue waitForDrawable:drawable]; }
	MTL4CommitOptions *options=[[mehClassMessage("MTL4CommitOptions","alloc") init] autorelease];
	MehCanvasFeedback *feedbackState=_feedback;
	[options addFeedbackHandler:^(id<MTL4CommitFeedback> feedback) {
		if (feedback.error) {
			@synchronized(feedbackState) { [feedbackState->error release]; feedbackState->error=[feedback.error retain]; }
		}
	}];
	[_queue commit:&_buffer count:1 options:options];
	if (drawable) { [_queue signalDrawable:drawable]; [drawable present]; }
	[_queue signalEvent:_completion value:++_serial];
	[vertexBuffer release]; [ms release];
	return NULL;
}

- (char *)redraw
{
	[self updateResolution];
	CAMetalLayer *layer=(CAMetalLayer *)[self layer];
	CGSize size=[self pixelSize];
	if (_stopped || !_hasScene || ![[self window] isVisible] || [self isHiddenOrHasHiddenAncestor] ||
		[mehClassMessage("NSApplication","sharedApplication") isHidden] || size.width==0 || size.height==0) { return NULL; }
	id<CAMetalDrawable> drawable=[layer nextDrawable];
	if (!drawable) { return NULL; }
	return [self renderTo:drawable.texture drawable:drawable];
}
- (char *)stage
{
	if (!_open || _savedPending) { return "canvas: staging requires an open, unstaged frame"; }
	_savedPending=_pending; _pending=[mehClassMessage("NSMutableArray","alloc") init]; return NULL;
}
- (char *)finishStage:(BOOL)commit
{
	if (!_savedPending) { return "canvas: no staged frame"; }
	NSMutableArray *stage=_pending; _pending=_savedPending; _savedPending=nil;
	if (commit) { [_pending addObjectsFromArray:stage]; }
	[stage release]; return NULL;
}
- (char *)gradient:(double *)rect axis:(double *)axis radial:(BOOL)radial stops:(meh_list *)positions colours:(meh_list *)colours mode:(int64_t)mode
{
	if (!mehFinite(rect,4) || !mehFinite(axis,4) || rect[2]<=0 || rect[3]<=0 || !mehCompositing(mode) ||
		(radial?(axis[2]<=0 || axis[3]<=0):(axis[2]==0 && axis[3]==0))) { return "canvas: invalid gradient geometry or compositing"; }
	for (int i=0;i<4;i++) { if (fabs(rect[i])>1e150 || fabs(axis[i])>1e6) { return "canvas: gradient exceeds the representable range"; } }
	MehGradient gradient={0}; gradient.axis=(vector_float4){axis[0],axis[1],axis[2],axis[3]}; gradient.radial=radial;
	char *e=mehGradientStops(positions,colours,&gradient); if (e) { return e; }
	double v[]={rect[0],rect[1],rect[2],rect[3],0,0,0}, c[]={1,1,1,1};
	e=[self draw:2 values:v colour:c]; if (e) { return e; }
	MehCanvasCommand *command=[_pending lastObject]; command->kind=8; command->compositing=mode;
	command->gradient=[mehClassMessage("NSData","alloc") initWithBytes:&gradient length:sizeof(gradient)];
	return NULL;
}
- (char *)space:(int64_t)space clip:(double *)clip
{
	if (!_open || (space!=0 && space!=1) || !mehFinite(clip,4) || (clip[2]<0 && clip[2]!=-1) || clip[3]<0) { return "canvas: invalid coordinate space or clip"; }
	for (int i=0;i<4;i++) { if (fabs(clip[i])>1e150) { return "canvas: clip exceeds the representable range"; } }
	MehCanvasCommand *cmd=[[[MehCanvasCommand alloc] init] autorelease];
	cmd->kind=10; cmd->values[0]=space; memcpy(cmd->values+1,clip,4*sizeof(double));
	[_pending addObject:cmd]; return NULL;
}
- (char *)begin:(double *)c
{
	if (_savedPending) { return "canvas: cannot Begin during staging"; }
	if (!mehColour(c)) { return "canvas: colour components must be finite and in [0, 1]"; }
	[_pending removeAllObjects]; memcpy(_pendingClear,c,sizeof(_pendingClear)); _open=YES; return NULL;
}
- (char *)draw:(int64_t)kind values:(double *)v colour:(double *)c
{
	if (!_open) { return "canvas: Begin is required before drawing"; }
	if (!mehFinite(v,7) || !mehColour(c)) { return "canvas: finite coordinates and valid colours are required"; }
	if (((kind==2 || kind==3) && (v[2]<=0 || v[3]<=0)) || ((kind==4 || kind==5) && v[2]<=0) ||
		((kind==1 || kind==3 || kind==5 || kind==7) && v[6]<=0)) { return "canvas: dimensions, radii and stroke thicknesses must be positive"; }
	// Ensure arithmetic stays representable, even with extreme finite input.
	for (int i=0;i<7;i++) { if (fabs(v[i])>1e150) { return "canvas: geometry exceeds the representable range"; } }
	MehCanvasCommand *cmd=[mehClassMessage("MehCanvasCommand","alloc") init];
	cmd->kind=kind; memcpy(cmd->values,v,sizeof(cmd->values)); memcpy(cmd->colour,c,sizeof(cmd->colour));
	[_pending addObject:cmd]; [cmd release]; return NULL;
}
- (char *)present
{
	if (!_open || _savedPending) { return "canvas: Present requires an unstaged open frame"; }
	NSMutableArray *old=_scene; _scene=_pending; _pending=old; [_pending removeAllObjects];
	memcpy(_clear,_pendingClear,sizeof(_clear)); _open=NO; _hasScene=YES;
	[self setNeedsDisplay:YES];
	return [self redraw];
}
- (char *)raster:(MehTextLayout *)text colour:(double *)colour density:(double)density result:(MehTextRaster **)result
{
	for (NSUInteger i=0;i<[_textCache count];i++) {
		MehTextRaster *raster=[_textCache objectAtIndex:i];
		if (raster->layout==text && raster->density==density && memcmp(raster->colour,colour,sizeof(raster->colour))==0) {
			[[raster retain] autorelease]; [_textCache removeObjectAtIndex:i]; [_textCache addObject:raster]; *result=raster; return NULL;
		}
	}
	MehTextRaster *raster=[[[MehTextRaster alloc] init] autorelease];
	raster->layout=[text retain]; raster->density=density; memcpy(raster->colour,colour,sizeof(raster->colour));
	char *e=mehRasterText(raster,_device); if (e) { return e; }
	if (raster->texture) { _textUploads++; }
	if (raster->bytes<=64*1024*1024) {
		while ([_textCache count]>=128 || _textCacheBytes+raster->bytes>64*1024*1024) {
			MehTextRaster *old=[_textCache objectAtIndex:0]; _textCacheBytes-=old->bytes; [_textCache removeObjectAtIndex:0];
		}
		[_textCache addObject:raster]; _textCacheBytes+=raster->bytes;
	}
	*result=raster; return NULL;
}
- (char *)text:(MehTextLayout *)text x:(double)x y:(double)y colour:(double *)colour
{ return [self text:text x:x y:y colour:colour mode:0 tint:NO]; }
- (char *)text:(MehTextLayout *)text x:(double)x y:(double)y colour:(double *)colour mode:(int64_t)mode tint:(BOOL)tint
{
	if (!_open) { return "text: Begin is required before drawing"; }
	if (!text) { return "text: layout is closed or invalid"; }
	if (!mehCompositing(mode)) { return "text: invalid compositing mode"; }
	if (!isfinite(x) || !isfinite(y) || fabs(x)>1e20 || fabs(y)>1e20 || !mehColour(colour)) { return "text: invalid position or colour"; }
	CGSize pixels=[self pixelSize];
	MehCanvasLayout current=[self layoutForWidth:pixels.width height:pixels.height];
	// Text preflight must use the same retained space as rendering, including a
	// private stage that inherits the preceding frame's coordinate space.
	MehCanvasCommand *space=nil;
	for (id command in [_pending reverseObjectEnumerator]) {
		if ([command isKindOfClass:objc_getClass("MehCanvasCommand")] && ((MehCanvasCommand *)command)->kind==10) { space=command; break; }
	}
	if (!space && _savedPending) {
		for (id command in [_savedPending reverseObjectEnumerator]) {
			if ([command isKindOfClass:objc_getClass("MehCanvasCommand")] && ((MehCanvasCommand *)command)->kind==10) { space=command; break; }
		}
	}
	if (space && space->values[0]==1) { current.pixelsPerUnit=[[self window] backingScaleFactor]; }
	if (current.pixelsPerUnit>0) {
		MehTextRaster *raster=nil;
		double white[]={1,1,1,1};
		char *e=[self raster:text colour:tint?white:colour density:current.pixelsPerUnit result:&raster];
		if (e) { return e; }
	}
	MehCanvasCommand *cmd=[[MehCanvasCommand alloc] init];
	cmd->text=[text retain]; cmd->values[0]=x; cmd->values[1]=y; memcpy(cmd->colour,colour,sizeof(cmd->colour));
	cmd->compositing=mode; cmd->tintColourGlyphs=tint;
	[_pending addObject:cmd]; [cmd release]; return NULL;
}
- (char *)upload:(meh_list *)pixels width:(int64_t)w height:(int64_t)h result:(uint64_t *)result
{
	if (w<=0 || h<=0 || w>16384 || h>16384 || w>INT64_MAX/4/h || pixels==NULL || pixels->length!=w*h*4) {
		return "canvas: invalid RGBA8 image dimensions or pixel storage";
	}
	MTLTextureDescriptor *d=[[mehClassMessage("MTLTextureDescriptor","alloc") init] autorelease];
	d.pixelFormat=MTLPixelFormatRGBA8Unorm_sRGB; d.width=w; d.height=h; d.storageMode=MTLStorageModeShared; d.usage=MTLTextureUsageShaderRead;
	id<MTLTexture> texture=[_device newTextureWithDescriptor:d];
	if (!texture) { return mehMetalError(@"canvas: image allocation",nil); }
	[texture replaceRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0 withBytes:pixels->items bytesPerRow:w*4];
	*result=_nextTexture++; [_textures setObject:texture forKey:mehNumber(*result)]; [texture release]; return NULL;
}
- (BOOL)hasScene { return _hasScene; }
- (id<MTLTexture>)texture:(uint64_t)t { return [_textures objectForKey:mehNumber(t)]; }
- (void)closeTexture:(uint64_t)t { [_textures removeObjectForKey:mehNumber(t)]; }
- (char *)image:(uint64_t)t values:(double *)v
{ return [self image:t values:v sampling:0]; }
- (char *)image:(uint64_t)t values:(double *)v sampling:(int64_t)sampling
{
	if (sampling!=0 && sampling!=1) { return "canvas: invalid sampling mode"; }
	id<MTLTexture> texture=[self texture:t];
	if (!texture) { return "canvas: texture is closed or invalid"; }
	double white[]={1,1,1,1};
	char *e=[self draw:2 values:v colour:white];
	if (!e) { MehCanvasCommand *cmd=[_pending lastObject]; cmd->kind=8; cmd->texture=[texture retain]; cmd->sampling=sampling; }
	return e;
}
- (char *)updateTexture:(uint64_t)t pixels:(meh_list *)pixels
{
	id<MTLTexture> texture=[self texture:t];
	if (!texture) { return "canvas: texture is closed or invalid"; }
	if (!pixels || !pixels->items || pixels->length!=(int64_t)(texture.width*texture.height*4)) {
		return "canvas: RGBA8 update must match the existing texture dimensions";
	}
	char *failure=[self wait]; if (failure) { return failure; }
	[texture replaceRegion:MTLRegionMake2D(0,0,texture.width,texture.height) mipmapLevel:0 withBytes:pixels->items bytesPerRow:texture.width*4];
	[self setNeedsDisplay:YES];
	return NULL;
}
- (char *)sprites:(meh_list *)handles geometry:(meh_list *)geometry count:(int64_t)count
{ return [self sprites:handles geometry:geometry colours:NULL modes:NULL count:count]; }
- (char *)sprites:(meh_list *)handles geometry:(meh_list *)geometry colours:(meh_list *)colours modes:(meh_list *)modes count:(int64_t)count
{
	if (!_open) { return "sprite: Begin is required before drawing"; }
	if (count<0 || count>INT64_MAX/12 || !handles || !geometry || (count && (!handles->items || !geometry->items)) || count>handles->length || count*12>geometry->length || (uint64_t)count>SIZE_MAX/sizeof(MehSpriteRecord)) { return "sprite: invalid staging arrays"; }
	if ((colours && (colours->length<count*4 || (count && !colours->items))) || (modes && (modes->length<count || (count && !modes->items)))) { return "sprite: invalid style arrays"; }
	NSMutableData *data=mehClassMessage("NSMutableData","data");
	NSMutableArray *textures=mehClassMessage("NSMutableArray","array");
	for (int64_t i=0;i<count;i++) {
		id<MTLTexture> texture=[self texture:((uint64_t *)handles->items)[i]];
		if (!texture) { return "sprite: texture is closed or invalid"; }
		MehSpriteRecord record={0}; memcpy(record.v,((double *)geometry->items)+i*12,sizeof(record.v)); record.texture=texture;
		for (int j=0;j<4;j++) { record.colour[j]=colours?((double *)colours->items)[i*4+j]:1; }
		record.compositing=modes?((int64_t *)modes->items)[i]:0;
		if (!mehColour(record.colour) || !mehCompositing(record.compositing)) { return "sprite: invalid tint or compositing mode"; }
		double *v=record.v;
		if (!mehFinite(v,12) || v[2]<=0 || v[3]<=0 || v[4]<0 || v[4]>1 || v[5]<0 || v[5]>1 || fabs(v[6])>1 || fabs(v[7])>1 || v[8]<0 || v[9]<0 || v[10]<=0 || v[11]<=0 || v[8]+v[10]>1 || v[9]+v[11]>1) { return "sprite: invalid geometry"; }
		for (int j=0;j<4;j++) { if (fabs(v[j])>1e20) { return "sprite: transform exceeds safe GPU range"; } }
		if (v[2]<FLT_MIN || v[3]<FLT_MIN) { return "sprite: dimensions exceed safe GPU range"; }
		[data appendBytes:&record length:sizeof(record)]; [textures addObject:texture];
	}
	MehSpriteSnapshot *snapshot=[mehClassMessage("MehSpriteSnapshot","alloc") init];
	snapshot->records=[data copy]; snapshot->textures=[textures copy];
	[_pending addObject:snapshot]; [snapshot release]; return NULL;
}
- (void)shutdown
{
	if (_stopped) { return; }
	_stopped=YES;
	[_textures removeAllObjects]; [_pending removeAllObjects]; [_scene removeAllObjects];
	[_textCache removeAllObjects]; _textCacheBytes=0;
	char *e=[self wait];
	if (e) {
		// Keep the entire renderer alive until the signal arrives. If the GPU never
		// completes, deliberately retain it rather than freeing referenced resources.
		NSLog(@"%s",e); [self retain];
		[_completion notifyListener:[[mehClassMessage("MTLSharedEventListener","alloc") init] autorelease]
			atValue:_serial block:^(id<MTLSharedEvent> event,uint64_t value) {
				(void)event; (void)value;
				dispatch_async(dispatch_get_main_queue(), ^{ [self release]; });
			}];
	}
}
- (void)dealloc
{
	[_device release]; [_compiler release]; [_queue release]; [_buffer release]; [_allocator release];
	[_arguments release]; [_residency release]; [_completion release]; [_plainPipeline release]; [_imagePipeline release]; [_sampler release]; [_nearestSampler release];
	[_savedPending release]; [_pending release]; [_scene release]; [_flightResources release]; [_textures release];
	[_textCache release];
	[_feedback release]; [_spritePipeline release]; [_instanceBuffer release];
	[_library release];
	for (int i=0;i<MehCompositeCount;i++) { [_imageModes[i] release]; [_spriteModes[i] release]; [_gradientModes[i] release]; [_plainModes[i] release]; }
	[super dealloc];
}
@end

API_AVAILABLE(macos(26.0))
static MehCanvasView *mehCanvas(uint64_t handle)
{
	MehWindowState *s=mehStateForHandle(handle);
	return s && !s->closed?(MehCanvasView *)s->canvas:nil;
}
char *canvasOpen(uint64_t handle)
{
	@autoreleasepool {
		MehWindowState *s=mehStateForHandle(handle);
		if (!s || s->closed) { return "canvas: application is closed or invalid"; }
		if (s->canvas) { return NULL; }
		if (@available(macOS 26.0,*)) {
			MehCanvasView *view=[mehClassMessage("MehCanvasView","alloc") initWithFrame:[[s->window contentView] bounds]];
			char *e=[view initialise];
			if (e) { [view release]; return e; }
			[view setAutoresizingMask:NSViewWidthSizable|NSViewHeightSizable];
			s->canvas=view;
			[s->window setContentView:view];
			[s->window makeFirstResponder:view];
			[view updateResolution];
			return NULL;
		}
		return "canvas: macOS 26 or later is required for Metal 4";
	}
}
void canvasSize(uint64_t h, meh_ret_canvasSize *out)
{
	@autoreleasepool {
		out->f0=0; out->f1=0; out->f2=NULL;
		if (@available(macOS 26.0,*)) {
			MehCanvasView *v=mehCanvas(h);
			if (!v) { out->f2="canvas: application is closed or canvas is uninitialised"; return; }
			[v updateResolution]; CGSize size=[v pixelSize]; out->f0=size.width; out->f1=size.height;
			return;
		}
		out->f2="canvas: application is closed or canvas is uninitialised";
	}
}
void canvasLayout(uint64_t h, meh_ret_canvasLayout *out)
{
	@autoreleasepool {
		*out=(meh_ret_canvasLayout){0};
		if (@available(macOS 26.0,*)) {
			MehCanvasView *v=mehCanvas(h);
			if (!v) { out->f5="canvas: invalid handle"; return; }
			[v updateResolution];
			CGSize size=[v pixelSize];
			MehCanvasLayout layout=[v layoutForWidth:size.width height:size.height];
			out->f0=layout.width; out->f1=layout.height; out->f2=layout.pixelsPerUnit;
			out->f3=layout.offsetX; out->f4=layout.offsetY;
			return;
		}
		out->f5="canvas: invalid handle";
	}
}
char *canvasSetResizeMode(uint64_t h, int64_t mode)
{
	if (@available(macOS 26.0,*)) { MehCanvasView *v=mehCanvas(h); return v?[v setResizeMode:mode]:"canvas: invalid handle"; }
	return "canvas: invalid handle";
}
void canvasResizeMode(uint64_t h, meh_ret_canvasResizeMode *out)
{
	if (@available(macOS 26.0,*)) { MehCanvasView *v=mehCanvas(h); out->f0=v?[v resizeMode]:0; out->f1=v?NULL:"canvas: invalid handle"; return; }
	out->f0=0; out->f1="canvas: invalid handle";
}
char *canvasBegin(uint64_t h,double r,double g,double b,double a)
{
	@autoreleasepool { if (@available(macOS 26.0,*)) { MehCanvasView *v=mehCanvas(h); double c[]={r,g,b,a}; return v?[v begin:c]:"canvas: invalid handle"; }; return "canvas: invalid handle"; }
}
char *canvasDraw(uint64_t h,int64_t kind,double x1,double y1,double x2,double y2,double x3,double y3,double t,double r,double g,double b,double a)
{
	@autoreleasepool { if (@available(macOS 26.0,*)) { MehCanvasView *v=mehCanvas(h); double p[]={x1,y1,x2,y2,x3,y3,t},c[]={r,g,b,a}; return v?[v draw:kind values:p colour:c]:"canvas: invalid handle"; }; return "canvas: invalid handle"; }
}
char *canvasPresent(uint64_t h)
{
	@autoreleasepool { if (@available(macOS 26.0,*)) { MehCanvasView *v=mehCanvas(h); return v?[v present]:"canvas: invalid handle"; }; return "canvas: invalid handle"; }
}
void canvasUpload(uint64_t h,int64_t width,int64_t height,meh_list *pixels,meh_ret_canvasUpload *out)
{
	@autoreleasepool { out->f0=0; if (@available(macOS 26.0,*)) { MehCanvasView *v=mehCanvas(h); out->f1=v?[v upload:pixels width:width height:height result:&out->f0]:"canvas: invalid handle"; return; }; out->f1="canvas: invalid handle"; }
}
char *canvasImage(uint64_t h,uint64_t texture,double x,double y,double w,double height)
{
	@autoreleasepool { if (@available(macOS 26.0,*)) { MehCanvasView *v=mehCanvas(h); double p[]={x,y,w,height,0,0,0}; return v?[v image:texture values:p]:"canvas: invalid handle"; }; return "canvas: invalid handle"; }
}
char *canvasSampledImage(uint64_t h,uint64_t texture,double x,double y,double w,double height,int64_t sampling)
{
	@autoreleasepool { if (@available(macOS 26.0,*)) { MehCanvasView *v=mehCanvas(h); double p[]={x,y,w,height,0,0,0}; return v?[v image:texture values:p sampling:sampling]:"canvas: invalid handle"; }; return "canvas: invalid handle"; }
}
char *canvasUpdate(uint64_t h,uint64_t texture,meh_list *pixels)
{
	@autoreleasepool { if (@available(macOS 26.0,*)) { MehCanvasView *v=mehCanvas(h); return v?[v updateTexture:texture pixels:pixels]:"canvas: invalid handle"; }; return "canvas: invalid handle"; }
}
void canvasTextureClose(uint64_t h,uint64_t texture) { @autoreleasepool { if (@available(macOS 26.0,*)) { [mehCanvas(h) closeTexture:texture]; } } }
void canvasTextureSize(uint64_t h,uint64_t texture,meh_ret_canvasTextureSize *out)
{
	@autoreleasepool { out->f0=0; out->f1=0; if (@available(macOS 26.0,*)) { id<MTLTexture> t=[mehCanvas(h) texture:texture]; out->f0=t.width; out->f1=t.height; } }
}

char *canvasSprites(uint64_t h, meh_list *textures, meh_list *geometry, int64_t count)
{
	@autoreleasepool { if (@available(macOS 26.0,*)) { MehCanvasView *v=mehCanvas(h); return v?[v sprites:textures geometry:geometry count:count]:"sprite: invalid canvas handle"; }; return "sprite: invalid canvas handle"; }
}

char *canvasTextStyle(uint64_t h, uint64_t layout, double x, double y, double r, double g, double b, double a, int64_t mode, bool tint)
{
	@autoreleasepool {
		if (!mehTextMain()) { return "text: operations require the main thread"; }
		if (@available(macOS 26.0,*)) {
			MehCanvasView *v=mehCanvas(h); double colour[]={r,g,b,a};
			return v?[v text:mehTextLayout(layout) x:x y:y colour:colour mode:mode tint:tint]:"text: invalid canvas handle";
		}
		return "text: invalid canvas handle";
	}
}

char *canvasText(uint64_t h, uint64_t layout, double x, double y, double r, double g, double b, double a)
{ return canvasTextStyle(h,layout,x,y,r,g,b,a,0,false); }

char *canvasStyledSprites(uint64_t h, meh_list *textures, meh_list *geometry, meh_list *colours, meh_list *modes, int64_t count)
{
	@autoreleasepool {
		if (@available(macOS 26.0,*)) {
			MehCanvasView *v=mehCanvas(h);
			return v?[v sprites:textures geometry:geometry colours:colours modes:modes count:count]:"sprite: invalid canvas handle";
		}
		return "sprite: invalid canvas handle";
	}
}

char *canvasStage(uint64_t h) { if (@available(macOS 26.0,*)) { MehCanvasView *v=mehCanvas(h); return v?[v stage]:"canvas: invalid handle"; }; return "canvas: invalid handle"; }
char *canvasFinishStage(uint64_t h, bool commit) { if (@available(macOS 26.0,*)) { MehCanvasView *v=mehCanvas(h); return v?[v finishStage:commit]:"canvas: invalid handle"; }; return "canvas: invalid handle"; }
char *canvasSpace(uint64_t h, int64_t space, double x, double y, double w, double height)
{
	if (@available(macOS 26.0,*)) { MehCanvasView *v=mehCanvas(h); double clip[]={x,y,w,height}; return v?[v space:space clip:clip]:"canvas: invalid handle"; }
	return "canvas: invalid handle";
}
void canvasPoints(uint64_t h, meh_ret_canvasPoints *out)
{
	*out=(meh_ret_canvasPoints){0};
	if (@available(macOS 26.0,*)) {
		MehCanvasView *v=mehCanvas(h);
		if (!v) { out->f3="canvas: invalid handle"; return; }
		out->f0=[v bounds].size.width; out->f1=[v bounds].size.height; out->f2=[[v window] backingScaleFactor];
		return;
	}
	out->f3="canvas: invalid handle";
}

char *canvasGradient(uint64_t h, double x, double y, double w, double height, double ax, double ay, double dx, double dy, bool radial, meh_list *positions, meh_list *colours, int64_t mode)
{
	@autoreleasepool {
		if (@available(macOS 26.0,*)) {
			MehCanvasView *v=mehCanvas(h); double rect[]={x,y,w,height},axis[]={ax,ay,dx,dy};
			return v?[v gradient:rect axis:axis radial:radial stops:positions colours:colours mode:mode]:"canvas: invalid handle";
		}
		return "canvas: invalid handle";
	}
}

uint64_t canvasCapture(uint64_t h,int64_t units,double x,double y,double width,double height)
{
	@autoreleasepool {
		if (@available(macOS 26.0,*)) {
			MehCanvasView *view=mehCanvas(h); if (!view || ![view hasScene] || (units!=0 && units!=1) || !isfinite(x) || !isfinite(y) || !isfinite(width) || !isfinite(height) || width<=0 || height<=0) { return 0; }
			CGSize pixels=[view pixelSize]; MehCanvasLayout layout=[view layoutForWidth:pixels.width height:pixels.height]; double scale=[[view window] backingScaleFactor],ox=0,oy=0;
			if (units==0) { scale=layout.pixelsPerUnit; ox=layout.offsetX; oy=layout.offsetY; }
			NSInteger left=floor(ox+x*scale),top=floor(oy+y*scale),right=ceil(ox+(x+width)*scale),bottom=ceil(oy+(y+height)*scale);
			if (left<0 || top<0 || right>pixels.width || bottom>pixels.height || right<=left || bottom<=top) { return 0; }
			id<MTLDevice> device=[(CAMetalLayer *)[view layer] device];
			MTLTextureDescriptor *descriptor=[[mehClassMessage("MTLTextureDescriptor","alloc") init] autorelease]; descriptor.pixelFormat=MTLPixelFormatBGRA8Unorm_sRGB; descriptor.width=pixels.width; descriptor.height=pixels.height; descriptor.storageMode=MTLStorageModeShared; descriptor.usage=MTLTextureUsageRenderTarget;
			id<MTLTexture> target=[device newTextureWithDescriptor:descriptor]; if (!target) { return 0; }
			char *error=[view renderTo:target drawable:nil]; if (!error) { error=[view wait]; }; if (error) { NSLog(@"gooey: snapshot rendering failed: %s",error); [target release]; return 0; }
			NSUInteger w=right-left,hh=bottom-top,bytes=w*hh*4; uint8_t *data=malloc(bytes); if (!data) { [target release]; return 0; }
			[target getBytes:data bytesPerRow:w*4 fromRegion:MTLRegionMake2D(left,top,w,hh) mipmapLevel:0]; [target release]; for (NSUInteger i=0;i<bytes;i+=4) { uint8_t red=data[i+2]; data[i+2]=data[i]; data[i]=red; }; meh_list storage={0}; storage.length=bytes; storage.items=(int64_t *)data; uint64_t texture=0; error=[view upload:&storage width:w height:hh result:&texture]; free(data); if (error) { NSLog(@"gooey: snapshot upload failed: %s",error); return 0; }; return texture;
		}
		return 0;
	}
}
