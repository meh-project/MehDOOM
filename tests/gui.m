#include "canvas.m"

char *NativeGUIRendering(void)
{
	@autoreleasepool {
		char *failure=NULL;
		meh_ret_windowOpen opened={0}; windowOpen("GUI readback",320,240,false,&opened);
		if (opened.f1) { return opened.f1; }
		uint64_t h=opened.f0; id<MTLTexture> target=nil; meh_ret_textFontOpen font={0}; meh_ret_textLayoutOpen text={0};
		CHECK(canvasOpen(h)==NULL,"initialise canvas");
		MehCanvasView *view=mehStateForHandle(h)->canvas;
		[mehStateForHandle(h)->window orderOut:nil];
		CHECK(canvasBegin(h,0,0,0,1)==NULL,"begin frame");
		CHECK(canvasDraw(h,2,0,0,1,.75,0,0,0,1,0,0,1)==NULL,"scene base");
		CHECK(canvasStage(h)==NULL,"stage GUI atomically");
		CHECK(canvasStage(h)!=NULL && canvasPresent(h)!=NULL,"reject nested staging and present");
		CHECK(canvasSpace(h,1,0,0,-0.5,20)!=NULL && canvasSpace(h,1,0,0,DBL_MAX,20)!=NULL,"reject invalid clip dimensions");
		CHECK(canvasSpace(h,1,40,30,80,60)==NULL,"point coordinates and clip");
		CHECK(canvasDraw(h,2,0,0,320,240,0,0,0,0,1,0,1)==NULL,"point overlay");
		CHECK(canvasSpace(h,0,0,0,-1,0)==NULL,"restore scene space");
		CHECK(canvasFinishStage(h,true)==NULL,"append GUI commands");
		CHECK(canvasStage(h)==NULL,"stage failed draw");
		CHECK(canvasDraw(h,2,0,0,1,.75,0,0,0,0,0,1,1)==NULL,"temporary draw");
		CHECK(canvasDraw(h,2,0,0,-1,1,0,0,0,1,1,1,1)!=NULL,"reject invalid draw");
		CHECK(canvasFinishStage(h,false)==NULL,"discard failed GUI stage");
		CHECK(canvasPresent(h)==NULL,"retain frame");
		target=mehTestTarget(view,320,240);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render retained GUI");
		CHECK(mehTestPixel(target,20,20,255,0,0) && mehTestPixel(target,60,50,0,255,0) && mehTestPixel(target,125,95,255,0,0),"point clipping and rollback");
		[target release]; target=mehTestTarget(view,640,480);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render larger retained snapshot");
		// Point roots retain point sizes; scene roots follow the resized viewport.
		CHECK(mehTestPixel(target,60,50,0,255,0) && mehTestPixel(target,200,150,255,0,0),"independent point and scene viewport");
		CHECK(canvasSetResizeMode(h,1)==NULL,"expand mode");
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"redraw expansion");
		CHECK(mehTestPixel(target,60,50,0,255,0),"point clip in expansion mode");
		CHECK(canvasBegin(h,0,0,0,1)==NULL && canvasSpace(h,1,0,0,-1,0)==NULL,"begin point text");
		textFontOpen(0,"",14,&font); CHECK(!font.f1,"open point font");
		textLayoutOpen(font.f0,"Point text",0,0,&text); CHECK(!text.f1,"shape point text");
		NSUInteger *uploads=(NSUInteger *)((char *)view+ivar_getOffset(class_getInstanceVariable([view class],"_textUploads")));
		NSUInteger before=*uploads;
		CHECK(canvasStage(h)==NULL && canvasText(h,text.f0,4,4,1,1,1,1)==NULL && canvasFinishStage(h,true)==NULL,"point text stage inherits coordinate space");
		CHECK(*uploads==before+1,"one point raster upload during preflight");
		CHECK(canvasPresent(h)==NULL && [view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render point text");
		CHECK(*uploads==before+1,"render reuses point preflight raster");
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && *uploads==before+1,"retained point text reuses upload");
done:
		[target release]; textLayoutClose(text.f0); textFontClose(font.f0); windowClose(h); return failure;
	}
}
