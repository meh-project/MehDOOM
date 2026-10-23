#include "canvas.m"

static BOOL mehResizeNear(double a, double b) { return fabs(a-b)<1e-8; }

static BOOL mehResizeDuringDispatch, mehTestingLiveResize;
static NSUInteger mehLiveRedraws;
static id<MTLTexture> mehLiveTarget;

@interface MehResizeTestView : MehCanvasView
@end
@implementation MehResizeTestView
- (BOOL)inLiveResize { return mehTestingLiveResize; }
- (char *)redraw
{
	[mehLiveTarget release];
	CGSize size=[self pixelSize];
	mehLiveTarget=mehTestTarget(self,size.width,size.height);
	mehLiveRedraws++;
	char *error=[self renderTo:mehLiveTarget drawable:nil];
	return error ?: [self wait];
}
@end

static void mehResizeDispatch(id app, SEL selector, NSEvent *event)
{
	(void)app; (void)selector; (void)event;
	if (mehResizeDuringDispatch) {
		[mehWindowState->delegate windowWillStartLiveResize:nil];
	}
}

static NSEvent *mehResizePointer(MehWindowState *s, NSEventType type, double x, double y)
{
	NSPoint point=[s->canvas convertPoint:NSMakePoint(x,y) toView:nil];
	return ((id (*)(id,SEL,NSEventType,NSPoint,NSUInteger,NSTimeInterval,NSInteger,NSGraphicsContext *,NSInteger,NSInteger,float))objc_msgSend)
		((id)objc_getClass("NSEvent"),@selector(mouseEventWithType:location:modifierFlags:timestamp:windowNumber:context:eventNumber:clickCount:pressure:),
		type,point,0,0,[s->window windowNumber],nil,1,1,1);
}

static char *mehResizeInputChecks(MehWindowState *s)
{
	char *failure=NULL;
	Method method=class_getInstanceMethod([NSApp class],@selector(sendEvent:));
	IMP original=method_setImplementation(method,(IMP)mehResizeDispatch);
	// Simulate AppKit's nested tracking loop returning after resize has ended.
	mehResizeDuringDispatch=YES;
	NSPoint edges[]={NSMakePoint(0,0),NSMakePoint(160,0),NSMakePoint(319,0),NSMakePoint(319,120),NSMakePoint(319,239),NSMakePoint(160,239),NSMakePoint(0,239),NSMakePoint(0,120)};
	for (NSUInteger i=0;i<8;i++) {
		CHECK(mehDispatchEvent(s,mehResizePointer(s,NSEventTypeLeftMouseDown,edges[i].x,edges[i].y)).Kind==0,"completed resize rejects its initiating edge or corner press");
	}
	mehResizeDuringDispatch=NO;
	CHECK(mehDispatchEvent(s,mehResizePointer(s,NSEventTypeLeftMouseDragged,100,100)).Kind==0,"resize drag is suppressed");
	CHECK(mehDispatchEvent(s,mehResizePointer(s,NSEventTypeLeftMouseUp,100,100)).Kind==0,"resize release is suppressed");
	CHECK(mehDispatchEvent(s,mehResizePointer(s,NSEventTypeLeftMouseDown,20,-10)).Kind==0,"chrome press is suppressed");
	Event press=mehDispatchEvent(s,mehResizePointer(s,NSEventTypeLeftMouseDown,64,64));
	CHECK(press.Kind==2 && mehResizeNear(press.X,.2) && mehResizeNear(press.Y,.2),"ordinary canvas click retains sprite placement coordinates");
	CHECK(mehDispatchEvent(s,mehResizePointer(s,NSEventTypeLeftMouseDragged,400,300)).Kind==1,"admitted drag continues outside canvas");
	CHECK(mehDispatchEvent(s,mehResizePointer(s,NSEventTypeLeftMouseUp,400,300)).Kind==3,"admitted release continues outside canvas");
	CHECK(mehDispatchEvent(s,mehResizePointer(s,NSEventTypeLeftMouseUp,64,64)).Kind==0,"released gesture no longer has capture");
done:
	mehResizeDuringDispatch=NO;
	method_setImplementation(method,original);
	return failure;
}

static Event mehResizeMouse(MehWindowState *s, double x, double y)
{
	return mehEventFromNative(mehResizePointer(s,NSEventTypeLeftMouseDown,x,y));
}

char *NativeResizeChecks(void)
{
	@autoreleasepool {
		char *failure=NULL;
		meh_ret_windowOpen opened={0};
		windowOpen("Resize GPU checks",320,240,false,&opened);
		if (opened.f1) { return opened.f1; }
		uint64_t h=opened.f0;
		MehWindowState *s=mehStateForHandle(h);
		id<MTLTexture> target=nil;
		meh_ret_textFontOpen font={0}; meh_ret_textLayoutOpen text={0};
		CHECK(canvasOpen(h)==NULL,"initialise resize canvas");
		MehCanvasView *view=s->canvas;
		failure=mehResizeInputChecks(s); if (failure) { goto done; }
		CHECK([view layerContentsRedrawPolicy]==NSViewLayerContentsRedrawDuringViewResize,"redraw layer during view resize");
		[s->window orderOut:nil];
		double backing=[s->window backingScaleFactor];
		NSUInteger unit=(NSUInteger)(320*backing);
		// Submit primitives, an image and a sprite once; resize and switch modes
		// without resubmitting or retaining the caller's staging arrays.
		uint8_t pixels[]={0,0,255,255};
		meh_list storage={0}; storage.length=4; storage.items=(int64_t *)pixels;
		meh_ret_canvasUpload upload={0}; canvasUpload(h,1,1,&storage,&upload);
		CHECK(upload.f1==NULL,"upload resize fixture");
		canvasBegin(h,0,0,0,1);
		canvasDraw(h,2,.1,.1,.2,.2,0,0,0,1,0,0,1);
		canvasImage(h,upload.f0,.4,.1,.2,.2);
		uint64_t id=upload.f0;
		double geometry[]={.7,.1,.2,.2,.5,.5,0,1,0,0,1,1};
		meh_list ids={0},values={0}; ids.length=1; ids.items=(int64_t *)&id;
		values.length=12; values.items=(int64_t *)geometry;
		CHECK(canvasSprites(h,&ids,&values,1)==NULL,"submit resize sprite");
		textFontOpen(1,"Helvetica",.1,&font);
		CHECK(font.f1==NULL,"open live resize text font");
		textLayoutOpen(font.f0,"H",0,0,&text);
		CHECK(text.f1==NULL && canvasText(h,text.f0,.1,.4,0,1,0,1)==NULL,"submit live resize text");
		CHECK(canvasPresent(h)==NULL,"retain resize scene");
		textLayoutClose(text.f0); textFontClose(font.f0);
		text.f0=font.f0=0;
		canvasTextureClose(h,upload.f0);
		// A wider window in scale mode centres the unchanged reference area.
		target=mehTestTarget(view,unit*2,unit*3/4);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render wide scale mode");
		CHECK(mehTestPixel(target,unit*.2,unit*.2,0,0,0) && mehTestPixel(target,unit*.7,unit*.2,255,0,0),"centred horizontal margins and fixed scene proportions");
		CHECK(mehTestPixel(target,unit*1.0,unit*.2,0,0,255) && mehTestPixel(target,unit*1.3,unit*.2,0,0,255),"images and sprites share scale viewport");
		[target release]; target=mehTestTarget(view,unit,unit*3/2);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render tall scale mode");
		CHECK(mehTestPixel(target,unit*.2,unit*.2,0,0,0) && mehTestPixel(target,unit*.2,unit*.575,255,0,0),"centred vertical margins");
		[target release]; target=mehTestTarget(view,unit*2,unit*3/2);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehTestPixel(target,unit*.4,unit*.4,255,0,0),"scale grows contents uniformly");
		CHECK(canvasSetResizeMode(h,1)==NULL,"select expand mode");
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render expanded retained scene");
		CHECK(mehTestPixel(target,unit*.2,unit*.2,255,0,0) && mehTestPixel(target,unit*.4,unit*.4,0,0,0),"expansion keeps content at original size");
		CHECK(mehTestPixel(target,unit*.5,unit*.2,0,0,255) && mehTestPixel(target,unit*.8,unit*.2,0,0,255),"images and sprites share expansion transform");
		[s->window setContentSize:NSMakeSize(640,480)];
		meh_ret_canvasLayout layout={0}; canvasLayout(h,&layout);
		CHECK(layout.f5==NULL && mehResizeNear(layout.f0,2) && mehResizeNear(layout.f1,1.5) && mehResizeNear(layout.f2,unit),"expanded visible scene bounds");
		Event mouse=mehResizeMouse(s,64,64);
		CHECK(mehResizeNear(mouse.X,.2) && mehResizeNear(mouse.Y,.2),"expanded input matches rendering");
		CHECK(canvasSetResizeMode(h,0)==NULL,"return to scale mode");
		[s->window setContentSize:NSMakeSize(640,240)];
		canvasLayout(h,&layout);
		CHECK(mehResizeNear(layout.f0,1) && mehResizeNear(layout.f1,.75) && mehResizeNear(layout.f3,unit*.5),"fixed scene bounds and centred viewport metadata");
		mouse=mehResizeMouse(s,224,64);
		CHECK(mehResizeNear(mouse.X,.2) && mehResizeNear(mouse.Y,.2),"scaled input subtracts margins");
		mouse=mehResizeMouse(s,0,64);
		CHECK(mouse.X<0,"margin input remains outside scene bounds");
		NSSize original=[view frame].size;
		[view setFrameSize:NSZeroSize];
		canvasLayout(h,&layout);
		CHECK(isfinite(layout.f0) && isfinite(layout.f1) && layout.f2==0,"zero sized scale canvas remains finite");
		meh_ret_canvasSize size={0}; canvasSize(h,&size);
		CHECK(size.f0==0 && size.f1==0,"zero sized drawable dimensions");
		CHECK(canvasSetResizeMode(h,1)==NULL,"switch mode while zero sized");
		canvasLayout(h,&layout);
		CHECK(layout.f0==0 && layout.f1==0 && layout.f2>0,"zero sized expansion retains its unit scale");
		[view setFrameSize:original];
		canvasLayout(h,&layout);
		CHECK(mehResizeNear(layout.f0,2) && mehResizeNear(layout.f1,.75),"restore original reference after zero size");
		// No display-link frames or application event pumping: each intermediate
		// size must synchronously redraw the immutable retained scene.
		object_setClass(view,objc_getClass("MehResizeTestView"));
		mehTestingLiveResize=YES;
		for (int mode=0;mode<2;mode++) {
			CHECK(canvasSetResizeMode(h,mode)==NULL,"select live resize mode");
			CHECK([view layerContentsPlacement]==(mode?NSViewLayerContentsPlacementTopLeft:NSViewLayerContentsPlacementScaleProportionallyToFit),"previous frame placement matches resize mode");
			NSSize sizes[]={NSMakeSize(480,360),NSMakeSize(280,210),NSMakeSize(320,240)};
			for (int i=0;i<3;i++) {
				NSUInteger count=mehLiveRedraws;
				[s->window setContentSize:sizes[i]];
				CHECK(mehLiveRedraws>count,"live resize redraws while animation is paused");
				CGSize pixels=[view pixelSize], drawable=[(CAMetalLayer *)[view layer] drawableSize];
				CHECK(CGSizeEqualToSize(pixels,drawable),"intermediate drawable resolution matches view");
				double scale=mode?unit:pixels.width;
				CHECK(mehTestPixel(mehLiveTarget,scale*.2,scale*.2,255,0,0),"live primitive preserves mode transform");
				CHECK(mehTestPixel(mehLiveTarget,scale*.5,scale*.2,0,0,255) && mehTestPixel(mehLiveTarget,scale*.8,scale*.2,0,0,255),"live images and sprites preserve mode transform");
				BOOL ink=NO;
				for (NSUInteger y=scale*.4;y<scale*.5 && !ink;y++) {
					for (NSUInteger x=scale*.1;x<scale*.2;x++) {
						uint8_t pixel[4];
						[mehLiveTarget getBytes:pixel bytesPerRow:4 fromRegion:MTLRegionMake2D(x,y,1,1) mipmapLevel:0];
						if (pixel[1]>200 && pixel[0]<10 && pixel[2]<10) { ink=YES; break; }
					}
				}
				CHECK(ink,"live retained text uses the same scene transform");
			}
		}
		mehTestingLiveResize=NO;
		object_setClass(view,objc_getClass("MehCanvasView"));
		[s->window orderFront:nil];
		CHECK([view redraw]==NULL && [view wait]==NULL,"normal presentation resumes after live resize");
	done:
		mehTestingLiveResize=NO;
		[mehLiveTarget release]; mehLiveTarget=nil;
		textLayoutClose(text.f0); textFontClose(font.f0);
		[target release];
		windowClose(h);
		return failure;
	}
}
