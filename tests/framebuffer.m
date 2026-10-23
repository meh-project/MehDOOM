#include "canvas.m"

char *NativeIndexedFrame(uint64_t handle, meh_list *rgba)
{
	@autoreleasepool {
		MehCanvasView *view=mehCanvas(handle);
		if (!view || !rgba || rgba->length!=320*200*4) { return "invalid title framebuffer fixture"; }
		id<MTLTexture> target=mehTestTarget(view,640,480);
		if (!target) { return "allocate title readback target"; }
		char *error=[view renderTo:target drawable:nil];
		if (!error) { error=[view wait]; }
		if (!error) {
			uint8_t *expected=(uint8_t *)rgba->items;
			for (int y=0;y<200 && !error;y++) {
				for (int x=0;x<320;x++) {
					uint8_t pixel[4];
					[target getBytes:pixel bytesPerRow:4 fromRegion:MTLRegionMake2D(x*2+1,(NSUInteger)((y+.5)*2.4),1,1) mipmapLevel:0];
					int source=(y*320+x)*4;
					if (abs(pixel[2]-expected[source])>3 || abs(pixel[1]-expected[source+1])>3 || abs(pixel[0]-expected[source+2])>3) {
						fprintf(stderr,"title pixel %d,%d differs from indexed palette output\n",x,y);
						error="title readback differs from indexed framebuffer"; break;
					}
				}
			}
		}
		[target release];
		return error;
	}
}

char *NativeFramebufferChecks(void)
{
	@autoreleasepool {
		char *failure=NULL;
		meh_ret_windowOpen opened={0}; windowOpen("Framebuffer checks",960,720,false,&opened);
		if (opened.f1) { return opened.f1; }
		uint64_t h=opened.f0;
		id<MTLTexture> target=nil;
		CHECK(canvasOpen(h)==NULL,"initialise framebuffer canvas");
		MehWindowState *s=mehStateForHandle(h);
		[s->window orderOut:nil];
		MehCanvasView *view=s->canvas;
		target=mehTestTarget(view,400,300);
		uint8_t pixels[]={255,0,0,255,0,255,0,255,0,0,255,255,255,255,255,255};
		meh_list storage={0}; storage.length=16; storage.items=(int64_t *)pixels;
		meh_ret_canvasUpload uploaded={0}; canvasUpload(h,2,2,&storage,&uploaded);
		CHECK(uploaded.f1==NULL,"upload reusable pixels");
		id original=[view texture:uploaded.f0];
		CHECK(canvasBegin(h,0,0,0,1)==NULL,"begin sampled image frame");
		CHECK(canvasSampledImage(h,uploaded.f0,0,0,.5,.75,1)==NULL,"draw nearest image");
		CHECK(canvasImage(h,uploaded.f0,.5,0,.5,.75)==NULL,"draw adjacent linear image with same texture");
		CHECK(canvasSampledImage(h,uploaded.f0,0,0,1,.75,2)!=NULL,"reject unknown sampling mode");
		CHECK(canvasPresent(h)==NULL && [view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render mixed sampling frame");
		CHECK(mehTestPixel(target,99,20,255,0,0) && mehTestPixel(target,100,20,0,255,0),"nearest sampling has a sharp texel boundary");
		CHECK(mehTestPixel(target,299,20,188,187,0),"adjacent same-texture draws preserve linear sampling");
		CHECK(canvasBegin(h,0,0,0,1)==NULL && canvasSampledImage(h,uploaded.f0,0,0,1,.75,1)==NULL && canvasPresent(h)==NULL,"retain full framebuffer image");
		for (int i=0;i<64;i++) {
			CHECK([view renderTo:target drawable:nil]==NULL,"submit GPU read before overwrite");
			pixels[0]=(i&1)?255:0; pixels[2]=(i&1)?0:255;
			CHECK(canvasUpdate(h,uploaded.f0,&storage)==NULL,"wait for outstanding GPU reads and update storage");
			CHECK([view texture:uploaded.f0]==original,"reuse the same GPU texture");
			CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render updated retained scene");
			CHECK(mehTestPixel(target,10,10,pixels[0],0,pixels[2]),"read back updated pixel orientation");
		}
		storage.length=15;
		CHECK(canvasUpdate(h,uploaded.f0,&storage)!=NULL,"reject update with wrong storage length");
		storage.length=16;
		[target release]; target=mehTestTarget(view,800,400);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"resize retained nearest framebuffer");
		CHECK(mehTestPixel(target,20,20,0,0,0) && mehTestPixel(target,780,20,0,0,0),"centre 4:3 frame with black side margins");
		CHECK(mehTestPixel(target,140,20,255,0,0) && mehTestPixel(target,660,20,0,255,0) && mehTestPixel(target,140,390,0,0,255),"preserve 4:3 proportions and top-left orientation after resize");
		canvasTextureClose(h,uploaded.f0);
		CHECK(canvasUpdate(h,uploaded.f0,&storage)!=NULL,"reject update after texture close");
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"retained scene owns closed texture until shutdown");
	done:
		[target release]; windowClose(h);
		return failure;
	}
}
