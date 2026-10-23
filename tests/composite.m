#include "canvas.m"

static NSUInteger mehCompositeCounter(MehCanvasView *view, const char *name)
{
	return *(NSUInteger *)((char *)view+ivar_getOffset(class_getInstanceVariable([view class],name)));
}

static double mehTestSRGB(double value)
{
	value=fmax(0,fmin(1,value));
	return value<=.0031308?value*12.92:1.055*pow(value,1/2.4)-.055;
}

// Independent Porter-Duff equations, including destination alpha.
static void mehExpectedComposite(int mode, const double *source, const double *destination, double *result)
{
	double a=source[3], b=destination[3];
	for (int i=0;i<4;i++) {
		double s=i==3?a:mehLinear(source[i])*a;
		double d=i==3?b:mehLinear(destination[i])*b;
		switch (mode) {
			case 0: result[i]=s+d*(1-a); break;
			case 1: result[i]=s; break;
			case 2: result[i]=s+d; break;
			case 3: result[i]=s*b; break;
			case 4: result[i]=s*(1-b); break;
			case 5: result[i]=s*b+d*(1-a); break;
			case 6: result[i]=s*(1-b)+d; break;
			case 7: result[i]=d*a; break;
			case 8: result[i]=d*(1-a); break;
			case 9: result[i]=s*(1-b)+d*a; break;
			case 10: result[i]=s*(1-b)+d*(1-a); break;
		}
	}
}

static BOOL mehCompositePixel(id<MTLTexture> target, NSUInteger x, NSUInteger y, const double *expected)
{
	uint8_t pixel[4];
	[target getBytes:pixel bytesPerRow:4 fromRegion:MTLRegionMake2D(x,y,1,1) mipmapLevel:0];
	int channels[]={pixel[2],pixel[1],pixel[0],pixel[3]};
	for (int i=0;i<4;i++) {
		int value=round((i==3?fmin(1,expected[i]):mehTestSRGB(expected[i]))*255);
		if (abs(channels[i]-value)>3) {
			fprintf(stderr,"composite pixel %lu,%lu channel %d: got %d expected %d\n",x,y,i,channels[i],value);
			return NO;
		}
	}
	return YES;
}

static char *mehCompositeEmoji(MehCanvasView *view, uint64_t handle, uint64_t font, id<MTLTexture> target)
{
	meh_ret_textLayoutOpen opened={0}; textLayoutOpen(font,"😀",0,0,&opened);
	if (opened.f1) { return opened.f1; }
	char *e=canvasBegin(handle,0,0,0,1);
	if (!e) { e=canvasTextStyle(handle,opened.f0,.1,.1,1,0,0,1,0,true); }
	textLayoutClose(opened.f0);
	if (!e) { e=canvasPresent(handle); }
	if (!e) { e=[view renderTo:target drawable:nil]; }
	if (!e) { e=[view wait]; }
	if (e) { return e; }
	NSUInteger bytes=target.width*target.height*4;
	uint8_t *pixels=malloc(bytes); if (!pixels) { return "composite: emoji readback allocation failed"; }
	[target getBytes:pixels bytesPerRow:target.width*4 fromRegion:MTLRegionMake2D(0,0,target.width,target.height) mipmapLevel:0];
	BOOL valid=YES,red=NO;
	for (NSUInteger i=0;i<bytes;i+=4) { if (pixels[i] || pixels[i+1]) { valid=NO; } if (pixels[i+2]>100) { red=YES; } }
	free(pixels);
	return valid && red?NULL:"composite: colour glyph tint failed";
}

static char *mehCompositeStyles(MehCanvasView *view, uint64_t h, id<MTLTexture> target)
{
	uint8_t pixel[]={204,102,51,255}; meh_list pixels={.length=4,.items=(int64_t *)pixel};
	meh_ret_canvasUpload uploaded={0}; canvasUpload(h,1,1,&pixels,&uploaded);
	if (uploaded.f1) { return uploaded.f1; }
	uint64_t ids[]={uploaded.f0,uploaded.f0};
	double geometry[]={.1,.1,.2,.2,.5,.5,0,1,0,0,1,1, .2,.2,.2,.2,.5,.5,0,1,0,0,1,1};
	double colour[]={.5,.8,.25,.6, 1,1,1,1}; int64_t mode[]={0,2};
	meh_list textures={.length=2,.items=(int64_t *)ids}, values={.length=24,.items=(int64_t *)geometry};
	meh_list colours={.length=8,.items=(int64_t *)colour}, modes={.length=2,.items=mode};
	canvasBegin(h,0,0,0,1); char *e=canvasStyledSprites(h,&textures,&values,&colours,&modes,1);
	canvasTextureClose(h,uploaded.f0);
	if (!e) { e=canvasPresent(h); }
	if (!e) { e=[view renderTo:target drawable:nil]; }
	if (!e) { e=[view wait]; }
	if (e) { return e; }
	double expected[]={mehLinear(.8)*mehLinear(.5)*.6,mehLinear(.4)*mehLinear(.8)*.6,mehLinear(.2)*mehLinear(.25)*.6,1};
	if (!mehCompositePixel(target,80,80,expected)) { return "composite: tint did not multiply sampled colour in linear light"; }
	for (int i=0;i<4;i++) { pixel[i]=255; }
	canvasUpload(h,1,1,&pixels,&uploaded); if (uploaded.f1) { return uploaded.f1; }
	ids[0]=ids[1]=uploaded.f0;
	double mixed[]={1,0,0,.5,0,0,1,.5}; memcpy(colour,mixed,sizeof(colour));
	canvasBegin(h,0,0,0,1); e=canvasStyledSprites(h,&textures,&values,&colours,&modes,2);
	canvasTextureClose(h,uploaded.f0);
	if (!e) { e=canvasPresent(h); }
	// Caller mutations must not change the mixed-mode snapshot.
	mode[0]=mode[1]=1; for (int i=0;i<8;i++) { colour[i]=1; }
	if (!e) { e=[view renderTo:target drawable:nil]; }
	if (!e) { e=[view wait]; }
	if (e) { return e; }
	NSUInteger calls=mehCompositeCounter(view,"_spriteDrawCalls");
	if (calls!=2 || !mehTestPixel(target,100,100,188,0,188)) { return "composite: texture runs did not preserve compositing order"; }
	id<MTLTexture> resized=mehTestTarget(view,800,600); if (!resized) { return "composite: resize target allocation failed"; }
	e=[view renderTo:resized drawable:nil]; if (!e) { e=[view wait]; }
	BOOL placed=mehTestPixel(resized,200,200,188,0,188); [resized release];
	return e?e:placed?NULL:"composite: retained styles changed on resize";
}

char *NativeCompositeChecks(void)
{
	@autoreleasepool {
		char *failure=NULL;
		meh_ret_windowOpen opened={0}; windowOpen("Composite GPU checks",320,240,false,&opened);
		if (opened.f1) { return opened.f1; }
		uint64_t h=opened.f0;
		id<MTLTexture> target=nil;
		meh_ret_textFontOpen font={0}; meh_ret_textLayoutOpen text={0};
		CHECK(canvasOpen(h)==NULL,"open compositing canvas");
		MehWindowState *s=mehStateForHandle(h); MehCanvasView *view=s->canvas; [s->window orderOut:nil];
		target=mehTestTarget(view,400,300); CHECK(target,"allocate compositing target");
		uint8_t white[]={255,255,255,255}; meh_list pixels={.length=4,.items=(int64_t *)white};
		meh_ret_canvasUpload uploaded={0}; canvasUpload(h,1,1,&pixels,&uploaded); CHECK(!uploaded.f1,"upload white sprite");
		uint64_t id=uploaded.f0;
		double geometry[]={.1,.1,.2,.2,.5,.5,0,1,0,0,1,1};
		double colour[]={.5,.6,.7,.3}, destination[]={.2,.6,.9,.4};
		int64_t mode=0;
		meh_list ids={.length=1,.items=(int64_t *)&id}, values={.length=12,.items=(int64_t *)geometry};
		meh_list colours={.length=4,.items=(int64_t *)colour}, modes={.length=1,.items=&mode};
		textFontOpen(1,"Helvetica",.1,&font); CHECK(!font.f1,"open compositing font");
		textLayoutOpen(font.f0,"H",0,0,&text); CHECK(!text.f1,"shape compositing text");
		MehTextRaster *raster=nil; double rasterWhite[]={1,1,1,1};
		CHECK([view raster:mehTextLayout(text.f0) colour:rasterWhite density:400 result:&raster]==NULL,"rasterise compositing text");
		NSUInteger bytes=raster->bytes;
		uint8_t *ink=malloc(bytes); CHECK(ink,"allocate glyph readback");
		[raster->texture getBytes:ink bytesPerRow:raster->texture.width*4 fromRegion:MTLRegionMake2D(0,0,raster->texture.width,raster->texture.height) mipmapLevel:0];
		NSUInteger tx=0,ty=0;
		for (NSUInteger i=0;i<bytes;i+=4) {
			if (ink[i+3]==255) { tx=round(40+raster->x*400+(i/4)%raster->texture.width); ty=round(40+raster->y*400+(i/4)/raster->texture.width); break; }
		}
		free(ink); CHECK(tx && ty,"find fully covered glyph pixel");
		for (mode=0;mode<11;mode++) {
			double expected[4]={0}; mehExpectedComposite(mode,colour,destination,expected);
			canvasBegin(h,destination[0],destination[1],destination[2],destination[3]);
			CHECK(canvasStyledSprites(h,&ids,&values,&colours,&modes,1)==NULL,"submit sprite mode");
			canvasPresent(h);
			CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render sprite mode");
			CHECK(mehCompositePixel(target,80,80,expected),"sprite alpha mode matches Porter-Duff equation");
			canvasBegin(h,destination[0],destination[1],destination[2],destination[3]);
			CHECK(canvasTextStyle(h,text.f0,.1,.1,colour[0],colour[1],colour[2],colour[3],mode,true)==NULL,"submit text mode");
			canvasPresent(h);
			CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render text mode");
			CHECK(mehCompositePixel(target,tx,ty,expected),"text alpha mode matches Porter-Duff equation");
		}
		NSUInteger uploads=mehCompositeCounter(view,"_textUploads");
		canvasBegin(h,0,0,0,1); canvasTextStyle(h,text.f0,.1,.1,0,1,0,.5,0,true); canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehCompositeCounter(view,"_textUploads")==uploads,"changing text tint and mode reuses the white raster");
		// Snapshot styles survive mutation of all borrowed staging arrays.
		mode=0; colour[0]=1; colour[1]=0; colour[2]=0; colour[3]=1;
		canvasBegin(h,0,0,0,1); canvasStyledSprites(h,&ids,&values,&colours,&modes,1);
		mode=1; colour[0]=0; colour[1]=1;
		canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehTestPixel(target,80,80,255,0,0),"sprite snapshot copies tint and compositing");
		canvasBegin(h,0,0,1,1); colour[3]=0;
		canvasStyledSprites(h,&ids,&values,&colours,&modes,1); canvasPresent(h);
		double zero[]={0,0,0,0};
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehCompositePixel(target,80,80,zero),"transparent sprite replace clears destination");
		canvasBegin(h,0,0,1,1); canvasTextStyle(h,text.f0,.1,.1,1,1,1,0,1,false); canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehCompositePixel(target,tx,ty,zero),"transparent text replace clears destination");
		canvasBegin(h,0,0,0,1);
		NSMutableArray *pending=object_getIvar(view,class_getInstanceVariable([view class],"_pending"));
		NSUInteger count=[pending count];
		mode=99;
		CHECK(canvasStyledSprites(h,&ids,&values,&colours,&modes,1)!=NULL && [pending count]==count,"invalid sprite mode leaves pending scene unchanged");
		CHECK(canvasTextStyle(h,text.f0,.1,.1,1,1,1,1,99,false)!=NULL && [pending count]==count,"invalid text mode leaves pending scene unchanged");
		mode=0; colour[0]=NAN;
		CHECK(canvasStyledSprites(h,&ids,&values,&colours,&modes,1)!=NULL && [pending count]==count,"invalid tint leaves pending scene unchanged");
		failure=mehCompositeEmoji(view,h,font.f0,target); if (failure) { goto done; }
		failure=mehCompositeStyles(view,h,target); if (failure) { goto done; }
		done:
		textLayoutClose(text.f0); textFontClose(font.f0); [target release]; windowClose(h);
		return failure;
	}
}
