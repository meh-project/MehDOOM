#include "composite.m"

char *NativeGradientChecks(void)
{
	@autoreleasepool {
		char *failure=NULL;
		meh_ret_windowOpen opened={0}; windowOpen("Gradient readback",320,240,false,&opened);
		if (opened.f1) { return opened.f1; }
		uint64_t h=opened.f0; id<MTLTexture> target=nil;
		CHECK(canvasOpen(h)==NULL,"initialise canvas");
		MehCanvasView *view=mehStateForHandle(h)->canvas;
		[mehStateForHandle(h)->window orderOut:nil];
		double offsets[]={0,1}, colours[]={1,0,0,1, 0,0,1,1};
		meh_list stops={.length=2,.items=(int64_t *)offsets}, rgba={.length=8,.items=(int64_t *)colours};
		CHECK(canvasBegin(h,0,0,0,1)==NULL,"begin frame");
		CHECK(canvasGradient(h,0,0,1,.75,0,0,1,0,false,&stops,&rgba,0)==NULL,"linear gradient");
		// The retained command must own its stops independently of the caller.
		colours[0]=0;
		CHECK(canvasPresent(h)==NULL,"retain gradient");
		target=mehTestTarget(view,320,240);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render linear gradient");
		CHECK(mehTestPixel(target,0,120,255,0,5) && mehTestPixel(target,159,120,188,0,187) && mehTestPixel(target,319,120,5,0,255),"linear interpolation in linear light");
		colours[0]=1;
		CHECK(canvasBegin(h,0,0,0,1)==NULL,"begin radial frame");
		CHECK(canvasGradient(h,0,0,1,.75,.5,.5,.5,.25,true,&stops,&rgba,0)==NULL,"elliptical radial gradient");
		CHECK(canvasPresent(h)==NULL && [view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render radial gradient");
		CHECK(mehTestPixel(target,159,119,254,0,24) && mehTestPixel(target,159,180,0,0,255),"elliptical radii");
		CHECK(canvasBegin(h,0,0,0,1)==NULL,"begin validation frame");
		CHECK(canvasGradient(h,0,0,1,.75,0,0,0,0,false,&stops,&rgba,0)!=NULL,"reject zero linear axis");
		CHECK(canvasGradient(h,0,0,1,.75,.5,.5,-1,1,true,&stops,&rgba,0)!=NULL,"reject negative radial radius");
		offsets[1]=-.1;
		CHECK(canvasGradient(h,0,0,1,.75,0,0,1,0,false,&stops,&rgba,0)!=NULL,"reject unordered stops");
		double manyOffsets[64],manyColours[256];
		for (int i=0;i<64;i++) { manyOffsets[i]=i/63.0; manyColours[i*4]=0; manyColours[i*4+1]=1; manyColours[i*4+2]=0; manyColours[i*4+3]=.5; }
		stops=(meh_list){.length=64,.items=(int64_t *)manyOffsets}; rgba=(meh_list){.length=256,.items=(int64_t *)manyColours};
		CHECK(canvasGradient(h,0,0,1,.75,0,0,1,0,false,&stops,&rgba,0)==NULL,"64 stops with alpha");
		CHECK(canvasPresent(h)==NULL && [view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render maximum stops");
		CHECK(mehTestPixel(target,160,120,0,188,0),"premultiplied alpha");
		stops.length=65;
		CHECK(canvasGradient(h,0,0,1,.75,0,0,1,0,false,&stops,&rgba,0)!=NULL,"reject excessive stops");
		double source[]={.8,.2,.4,.5}, destination[]={.25,.5,.75,.6};
		offsets[1]=1;
		for (int i=0;i<8;i++) { colours[i]=source[i%4]; }
		stops=(meh_list){.length=2,.items=(int64_t *)offsets}; rgba=(meh_list){.length=8,.items=(int64_t *)colours};
		for (int mode=0;mode<MehCompositeCount;mode++) {
			CHECK(canvasBegin(h,destination[0],destination[1],destination[2],destination[3])==NULL,"begin compositing frame");
			CHECK(canvasGradient(h,0,0,1,.75,0,0,1,0,false,&stops,&rgba,mode)==NULL,"gradient compositing mode");
			CHECK(canvasPresent(h)==NULL && [view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render gradient compositing");
			double expected[4]; mehExpectedComposite(mode,source,destination,expected);
			CHECK(mehCompositePixel(target,160,120,expected),"gradient Porter-Duff equations");
		}
	done:
		[target release]; windowClose(h); return failure;
	}
}
