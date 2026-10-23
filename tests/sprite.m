#include "canvas.m"

static NSUInteger mehSpriteCounter(MehCanvasView *view, const char *name)
{
	return *(NSUInteger *)((char *)view+ivar_getOffset(class_getInstanceVariable([view class],name)));
}

char *NativeSpriteChecks(void)
{
	@autoreleasepool {
		char *failure=NULL;
		meh_ret_windowOpen opened={0}; windowOpen("Sprite GPU checks",320,240,false,&opened);
		if (opened.f1) { return opened.f1; }
		uint64_t h=opened.f0;
		MehWindowState *s=mehStateForHandle(h);
		id<MTLTexture> target=nil;
		CHECK(canvasOpen(h)==NULL,"initialise sprite canvas");
		MehCanvasView *view=s->canvas;
		[s->window orderOut:nil];
		target=mehTestTarget(view,400,300);
		uint8_t pixels[]={255,0,0,255,0,255,0,255,0,0,255,255,255,255,255,255};
		meh_list storage={0}; storage.length=16; storage.items=(int64_t *)pixels;
		meh_ret_canvasUpload uploaded={0}; canvasUpload(h,2,2,&storage,&uploaded);
		CHECK(uploaded.f1==NULL,"upload sprite sheet once");
		uint64_t handles[3]={uploaded.f0,uploaded.f0,uploaded.f0};
		double geometry[36]={.1,.1,.4,.4,.5,.5,0,1,0,0,1,1};
		meh_list ids={0},values={0}; ids.items=(int64_t *)handles; ids.length=3; values.items=(int64_t *)geometry; values.length=36;
		CHECK(canvasSprites(h,&ids,&values,1)!=NULL,"bulk draw requires Begin");
		canvasBegin(h,0,0,0,1);
		CHECK(canvasSprites(h,&ids,&values,1)==NULL,"submit full sprite");
		// Snapshot copies borrowed geometry and texture handles.
		geometry[0]=.7; handles[0]=0;
		canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render copied sprite snapshot");
		CHECK(mehTestPixel(target,45,45,255,0,0) && mehTestPixel(target,195,45,0,255,0) && mehTestPixel(target,45,195,0,0,255) && mehTestPixel(target,195,195,255,255,255),"sprite top-left orientation");
		handles[0]=uploaded.f0; geometry[0]=.1; geometry[6]=1; geometry[7]=0;
		canvasBegin(h,0,0,0,1); canvasSprites(h,&ids,&values,1); canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render clockwise rotation");
		CHECK(mehTestPixel(target,45,45,0,0,255) && mehTestPixel(target,195,45,255,0,0) && mehTestPixel(target,45,195,255,255,255) && mehTestPixel(target,195,195,0,255,0),"positive rotation is clockwise");
		geometry[4]=0; geometry[5]=0; geometry[0]=.5;
		canvasBegin(h,0,0,0,1); canvasSprites(h,&ids,&values,1); canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render custom pivot");
		CHECK(mehTestPixel(target,45,45,0,0,255) && mehTestPixel(target,195,45,255,0,0) && mehTestPixel(target,220,45,0,0,0),"rotate around unrotated top-left pivot");
		geometry[0]=.1; geometry[4]=.5; geometry[5]=.5; geometry[6]=0; geometry[7]=1;
		geometry[8]=.5; geometry[9]=0; geometry[10]=.5; geometry[11]=.5;
		canvasBegin(h,0,0,0,1); canvasSprites(h,&ids,&values,1); canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehTestPixel(target,160,80,0,255,0),"crop arbitrary atlas rectangle");
		// Failure after a valid first record must leave pending primitives untouched.
		canvasBegin(h,0,0,0,1); canvasDraw(h,2,.1,.1,.4,.4,0,0,0,1,0,0,1);
		memcpy(geometry+12,geometry,12*sizeof(double)); handles[1]=0;
		CHECK(canvasSprites(h,&ids,&values,2)!=NULL,"validate entire bulk submission");
		canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehTestPixel(target,160,80,255,0,0),"invalid bulk draw is atomic");
		handles[1]=uploaded.f0; geometry[0]=1e100;
		canvasBegin(h,0,0,0,1);
		CHECK(canvasSprites(h,&ids,&values,1)!=NULL,"reject unsafe GPU range");
		geometry[0]=.1;
		// Primitive behind, sprite at submission position, primitive ahead.
		canvasDraw(h,2,.05,.05,.5,.5,0,0,0,1,0,0,1); canvasSprites(h,&ids,&values,1);
		canvasDraw(h,2,.25,.2,.05,.05,0,0,0,0,0,1,1); canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehTestPixel(target,160,80,0,255,0) && mehTestPixel(target,30,30,255,0,0) && mehTestPixel(target,110,90,0,0,255),"mixed sprite and primitive order");
		// Two translucent textures blend in submission order in linear light.
		uint8_t red[]={255,0,0,128},blue[]={0,0,255,128}; storage.length=4;
		meh_ret_canvasUpload a={0},b={0}; storage.items=(int64_t *)red; canvasUpload(h,1,1,&storage,&a);
		storage.items=(int64_t *)blue; canvasUpload(h,1,1,&storage,&b);
		CHECK(a.f1==NULL && b.f1==NULL,"upload translucent sprite fixtures");
		handles[0]=a.f0; handles[1]=b.f0; geometry[8]=0; geometry[9]=0; geometry[10]=1; geometry[11]=1;
		memcpy(geometry+12,geometry,12*sizeof(double));
		canvasBegin(h,0,0,0,1); canvasSprites(h,&ids,&values,2); canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehTestPixel(target,100,100,137,0,188),"translucent sprite overlap order");
		// Thousands of consecutive records share one draw and reuse a warmed buffer.
		NSUInteger total=4096;
		uint64_t *manyIds=calloc(total,sizeof(uint64_t)); double *manyValues=calloc(total*12,sizeof(double));
		CHECK(manyIds && manyValues,"allocate bulk fixture");
		for (NSUInteger i=0;i<total;i++) { manyIds[i]=uploaded.f0; memcpy(manyValues+i*12,geometry,12*sizeof(double)); manyValues[i*12+2]=.001; manyValues[i*12+3]=.001; }
		meh_list manyHandles={0},manyGeometry={0}; manyHandles.items=(int64_t *)manyIds; manyHandles.length=total; manyGeometry.items=(int64_t *)manyValues; manyGeometry.length=total*12;
		canvasBegin(h,0,0,0,1);
		char *bulkError=canvasSprites(h,&manyHandles,&manyGeometry,total); free(manyIds); free(manyValues);
		CHECK(bulkError==NULL,"bulk sheet snapshot"); canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehSpriteCounter(view,"_spriteDrawCalls")==1,"4096 sprites use one instanced draw");
		NSUInteger capacity=mehSpriteCounter(view,"_instanceCapacity"),growths=mehSpriteCounter(view,"_instanceGrowths");
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehSpriteCounter(view,"_instanceCapacity")==capacity && mehSpriteCounter(view,"_instanceGrowths")==growths,"reuse warmed GPU capacity");
		handles[0]=a.f0; handles[1]=b.f0; handles[2]=a.f0; memcpy(geometry+24,geometry,12*sizeof(double));
		canvasBegin(h,0,0,0,1); canvasSprites(h,&ids,&values,3); canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehSpriteCounter(view,"_spriteDrawCalls")==3,"alternating textures keep separate runs");
		geometry[12]=2; // Offscreen different texture remains a run boundary.
		canvasBegin(h,0,0,0,1); canvasSprites(h,&ids,&values,3); canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehSpriteCounter(view,"_spriteDrawCalls")==2,"culling does not join separated texture runs");
		// A taller resize reveals a retained sprite previously below the canvas.
		handles[0]=uploaded.f0; geometry[0]=.1; geometry[1]=.9; geometry[2]=.2; geometry[3]=.2;
		geometry[8]=.5; geometry[9]=0; geometry[10]=.5; geometry[11]=.5;
		canvasBegin(h,0,0,0,1); canvasSprites(h,&ids,&values,1); canvasTextureClose(h,uploaded.f0); canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehSpriteCounter(view,"_spriteDrawCalls")==0,"cull offscreen retained sprite");
		NSUInteger unit=(NSUInteger)(320*[s->window backingScaleFactor]);
		[target release]; target=mehTestTarget(view,unit,unit*3/2);
		CHECK(canvasSetResizeMode(h,1)==NULL,"expand canvas for retained culling check");
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehTestPixel(target,unit*.25,unit*.95,0,255,0),"resize reveals retained sprite after texture Close");
		// Timeout must preserve the reusable instance buffer as well as textures.
		CHECK([view renderTo:target drawable:nil]==NULL,"submit sprite timeout fixture");
		id<MTLSharedEvent> completion=object_getIvar(view,class_getInstanceVariable([view class],"_completion"));
		uint64_t *serial=(uint64_t *)((char *)view+ivar_getOffset(class_getInstanceVariable([view class],"_serial")));
		CHECK([completion waitUntilSignaledValue:*serial timeoutMS:5000],"complete actual sprite GPU work");
		id buffer=object_getIvar(view,class_getInstanceVariable([view class],"_instanceBuffer"));
		NSMutableArray *resources=object_getIvar(view,class_getInstanceVariable([view class],"_flightResources"));
		uint64_t realSerial=*serial; *serial=realSerial+1;
		char *timeout=[view renderTo:target drawable:nil]; *serial=realSerial;
		CHECK(timeout!=NULL && [resources containsObject:buffer] && object_getIvar(view,class_getInstanceVariable([view class],"_instanceBuffer"))==buffer,"timeout preserves instance buffer without reuse");
		[s->window makeKeyAndOrderFront:nil]; mehTestPump(.2);
		CHECK([view wait]==NULL,"sprite exposure redraw");
		windowClose(h);
		CHECK(canvasSprites(h,&ids,&values,1)!=NULL,"shutdown rejects stale sprite submission");
	done:
		[target release]; windowClose(h); return failure;
	}
}
