#include "application.m"

static id<MTLTexture> mehTestTarget(MehCanvasView *view, NSUInteger w, NSUInteger h)
{
	id<MTLDevice> device=[(CAMetalLayer *)[view layer] device];
	MTLTextureDescriptor *d=[[mehClassMessage("MTLTextureDescriptor","alloc") init] autorelease];
	d.pixelFormat=MTLPixelFormatBGRA8Unorm_sRGB; d.width=w; d.height=h;
	d.storageMode=MTLStorageModeShared; d.usage=MTLTextureUsageRenderTarget;
	return [device newTextureWithDescriptor:d];
}

static BOOL mehTestPixel(id<MTLTexture> target, NSUInteger x, NSUInteger y, int r, int g, int b)
{
	uint8_t pixel[4];
	[target getBytes:pixel bytesPerRow:4 fromRegion:MTLRegionMake2D(x,y,1,1) mipmapLevel:0];
	if (abs(pixel[2]-r)>3 || abs(pixel[1]-g)>3 || abs(pixel[0]-b)>3) {
		fprintf(stderr,"pixel %lu,%lu: got %d,%d,%d expected %d,%d,%d\n",x,y,pixel[2],pixel[1],pixel[0],r,g,b);
		return NO;
	}
	return YES;
}

char *NativeCanvasChecks(void)
{
	@autoreleasepool {
		char *failure=NULL;
		meh_ret_windowOpen opened={0}; windowOpen("GPU checks",320,240,false,&opened);
		if (opened.f1) { return opened.f1; }
		uint64_t h=opened.f0;
		MehWindowState *s=mehStateForHandle(h);
		id<MTLTexture> target=nil;
		CHECK(canvasOpen(h)==NULL,"initialise Metal 4 canvas");
		CHECK(canvasOpen(h)==NULL,"initialise once");
		MehCanvasView *view=s->canvas;
		NSPoint location=[view convertPoint:NSMakePoint(80,40) toView:nil];
		NSEvent *mouse=((id (*)(id,SEL,NSEventType,NSPoint,NSUInteger,NSTimeInterval,NSInteger,NSGraphicsContext *,NSInteger,NSInteger,float))objc_msgSend)
			((id)objc_getClass("NSEvent"),@selector(mouseEventWithType:location:modifierFlags:timestamp:windowNumber:context:eventNumber:clickCount:pressure:),
			NSEventTypeLeftMouseDown,location,NSEventModifierFlagShift,0,[s->window windowNumber],nil,1,1,1.0f);
		Event event=mehEventFromNative(mouse);
		CHECK(event.Kind==2 && event.Code==0 && event.Modifiers==NSEventModifierFlagShift && fabs(event.X-.25)<1e-9 && fabs(event.Y-.125)<1e-9,"mouse events use top-left scene coordinates and preserve fields");
		[s->window orderOut:nil];
		CHECK(canvasPresent(h)!=NULL,"reject unopened frame");
		CHECK(canvasBegin(h,NAN,0,0,1)!=NULL,"reject nonfinite colour");
		CHECK(canvasBegin(h,2,0,0,1)!=NULL,"reject colour range");
		CHECK(canvasBegin(h,0,0,0,1)==NULL,"begin frame");
		CHECK(canvasDraw(h,2,0,0,-1,1,0,0,0,1,0,0,1)!=NULL,"reject negative rectangle");
		CHECK(canvasDraw(h,1,0,0,1,1,0,0,0,1,0,0,1)!=NULL,"reject zero stroke");
		CHECK(canvasDraw(h,6,INFINITY,0,1,1,0,0,0,1,0,0,1)!=NULL,"reject infinite coordinates");
		CHECK(canvasDraw(h,2,0,0,.1,.1,0,0,0,1,0,0,1)==NULL,"draw unfinished frame");
		CHECK(canvasBegin(h,.2,.3,.4,1)==NULL,"replace unfinished frame");
		CHECK(canvasPresent(h)==NULL,"retain hidden scene");
		target=mehTestTarget(view,400,300);
		CHECK(target!=nil,"allocate readback target");
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"submit and complete Metal 4 clear");
		CHECK(mehTestPixel(target,10,10,51,77,102),"sRGB clear and replaced frame");
		canvasBegin(h,0,0,0,1);
		canvasDraw(h,2,.1,.1,.3,.2,0,0,0,1,0,0,1);
		canvasDraw(h,2,.2,.15,.1,.1,0,0,0,0,0,1,.5);
		canvasDraw(h,4,.65,.25,.1,0,0,0,0,0,1,0,1);
		canvasDraw(h,1,.1,.5,.4,.5,0,0,.02,1,1,1,1);
		canvasDraw(h,6,.6,.5,.9,.5,.75,.65,0,1,1,0,1);
		canvasDraw(h,1,.95,.7,.95,.7,0,0,.03,1,1,1,1);
		canvasDraw(h,6,.05,.7,.1,.7,.15,.7,0,1,1,1,1);
		canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render primitives");
		CHECK(mehTestPixel(target,50,50,255,0,0),"top-left rectangle placement");
		CHECK(mehTestPixel(target,100,80,188,0,188),"submission order and linear alpha blending");
		CHECK(mehTestPixel(target,260,100,0,255,0) && mehTestPixel(target,296,100,0,255,0) && mehTestPixel(target,260,136,0,255,0),"circle equal pixel radii");
		CHECK(mehTestPixel(target,304,100,0,0,0) && mehTestPixel(target,260,144,0,0,0),"circle outside equal radii");
		CHECK(mehTestPixel(target,80,200,255,255,255) && mehTestPixel(target,300,220,255,255,0),"line and triangle placement");
		CHECK(mehTestPixel(target,380,280,0,0,0) && mehTestPixel(target,40,280,0,0,0),"degenerate shapes draw nothing");
		canvasBegin(h,0,0,0,1);
		canvasDraw(h,3,.1,.1,.2,.2,0,0,.02,1,1,1,.5);
		canvasDraw(h,5,.5,.2,.1,0,0,0,.02,1,0,0,1);
		canvasDraw(h,7,.65,.1,.9,.1,.75,.35,.02,0,1,0,.5);
		canvasDraw(h,2,-.1,.5,.2,.1,0,0,0,0,0,1,1);
		canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render strokes and clipped geometry");
		CHECK(mehTestPixel(target,40,40,188,188,188) && mehTestPixel(target,80,80,0,0,0),"rectangle stroke has one alpha contribution and an empty interior");
		CHECK(mehTestPixel(target,240,80,255,0,0) && mehTestPixel(target,200,80,0,0,0),"circle stroke ring");
		CHECK(mehTestPixel(target,300,40,0,188,0) && mehTestPixel(target,300,70,0,0,0),"triangle stroke and interior");
		CHECK(mehTestPixel(target,4,220,0,0,255) && mehTestPixel(target,50,220,0,0,0),"clip to canvas bounds");
		// Top-left red, top-right green, bottom-left blue, bottom-right white.
		uint8_t pixels[]={255,0,0,255,0,255,0,255,0,0,255,255,255,255,255,255};
		meh_list storage={0}; storage.length=16; storage.items=(int64_t *)pixels;
		meh_ret_canvasUpload uploaded={0}; canvasUpload(h,2,2,&storage,&uploaded);
		CHECK(uploaded.f1==NULL,"upload corner image");
		canvasBegin(h,0,0,0,1); canvasImage(h,uploaded.f0,.1,.1,.4,.4);
		canvasTextureClose(h,uploaded.f0);
		CHECK(canvasImage(h,uploaded.f0,0,0,1,1)!=NULL,"reject closed image");
		canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render retained closed image");
		CHECK(mehTestPixel(target,45,45,255,0,0) && mehTestPixel(target,195,45,0,255,0) && mehTestPixel(target,45,195,0,0,255) && mehTestPixel(target,195,195,255,255,255),"scaled image orientation");
		CHECK(mehTestPixel(target,120,120,188,190,190),"linear image sampling");
		// Inject an unsignalled completion value after real GPU work has finished.
		// The timeout must leave every in-flight allocation retained.
		CHECK([view renderTo:target drawable:nil]==NULL,"submit timeout fixture");
		Ivar eventIvar=class_getInstanceVariable([view class],"_completion");
		id<MTLSharedEvent> completion=object_getIvar(view,eventIvar);
		uint64_t *serial=(uint64_t *)((char *)view+ivar_getOffset(class_getInstanceVariable([view class],"_serial")));
		CHECK([completion waitUntilSignaledValue:*serial timeoutMS:5000],"complete real timeout fixture submission");
		NSMutableArray *resources=object_getIvar(view,class_getInstanceVariable([view class],"_flightResources"));
		NSUInteger retained=[resources count];
		uint64_t realSerial=*serial; *serial=realSerial+1;
		char *timeout=[view wait];
		*serial=realSerial;
		CHECK(timeout!=NULL && [resources count]==retained && retained>0,"timeout preserves resources until GPU completion");
		[target release]; target=mehTestTarget(view,800,400);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehTestPixel(target,200,90,255,0,0),"retained scene uses resized transform");
		[s->window setContentSize:NSMakeSize(400,200)];
		meh_ret_canvasSize size={0}; canvasSize(h,&size);
		CHECK(size.f2==NULL && size.f0==400*[s->window backingScaleFactor] && size.f1==200*[s->window backingScaleFactor],"drawable dimensions exclude decorations at Retina scale");
		[view viewDidChangeBackingProperties];
		[s->window makeKeyAndOrderFront:nil]; mehTestPump(.2);
		CHECK([view wait]==NULL,"redraw on exposure");
		failure=mehTestNativeMenus(s); if (failure) { goto done; }
		windowRequestQuit(h); CHECK(mehNextEvent(h).Kind==8,"defer quit");
		windowResolveQuit(h,false); CHECK(canvasBegin(h,0,0,0,1)==NULL,"cancellation preserves canvas");
		windowRequestQuit(h); mehNextEvent(h); windowResolveQuit(h,true);
		CHECK(canvasBegin(h,0,0,0,1)!=NULL,"approved quit invalidates canvas");
	done:
		[target release]; windowClose(h);
		return failure;
	}
}
