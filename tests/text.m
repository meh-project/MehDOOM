#include "canvas.m"

static NSUInteger mehTextCounter(MehCanvasView *view, const char *name)
{
	return *(NSUInteger *)((char *)view+ivar_getOffset(class_getInstanceVariable([view class],name)));
}

static char *mehTextCacheChecks(MehCanvasView *view, MehTextLayout *layout)
{
	NSMutableArray *cache=object_getIvar(view,class_getInstanceVariable([view class],"_textCache"));
	for (int i=0;i<130;i++) {
		double colour[]={0,i/130.0,1,1}; MehTextRaster *raster=nil;
		char *e=[view raster:layout colour:colour density:400 result:&raster]; if (e) { return e; }
	}
	if ([cache count]!=128 || mehTextCounter(view,"_textCacheBytes")>64*1024*1024) { return "text: cache limits failed"; }
	MehTextRaster *old=[cache objectAtIndex:0];
	double colour[4]; memcpy(colour,old->colour,sizeof(colour));
	MehTextRaster *raster=nil;
	NSUInteger uploads=mehTextCounter(view,"_textUploads");
	char *e=[view raster:layout colour:colour density:400 result:&raster]; if (e) { return e; }
	if (raster!=old || [cache lastObject]!=old || mehTextCounter(view,"_textUploads")!=uploads) { return "text: cache hit did not refresh LRU"; }
	MehTextRaster *first=nil;
	for (int i=0;i<50;i++) {
		@autoreleasepool {
			double largeColour[]={1,i/50.0,0,1};
			e=[view raster:layout colour:largeColour density:10000 result:&raster]; if (e) { return e; }
			if (!i) { first=[raster retain]; }
		}
	}
	BOOL evicted=![cache containsObject:first]; [first release];
	if (!evicted || [cache count]>=128 || mehTextCounter(view,"_textCacheBytes")>64*1024*1024) { return "text: memory cap did not evict LRU rasters"; }
	uploads=mehTextCounter(view,"_textUploads");
	// A valid raster above 64 MiB is uploaded, but never retained by the cache.
	for (int i=0;i<2;i++) {
		@autoreleasepool {
			e=[view raster:layout colour:colour density:70000 result:&raster]; if (e) { return e; }
			if (raster->bytes<=64*1024*1024 || [cache containsObject:raster]) { return "text: oversized raster was cached"; }
		}
	}
	if (mehTextCounter(view,"_textUploads")!=uploads+2) { return "text: uncached raster was reused"; }
	return NULL;
}

static char *mehTextUnicodeChecks(MehCanvasView *view, uint64_t font)
{
	meh_ret_textFontOpen serif={0}; meh_ret_textLayoutOpen ligature={0};
	textFontOpen(1,"Times-Roman",.1,&serif);
	textLayoutOpen(serif.f0,"fi",0,0,&ligature);
	MehTextLayout *joined=mehTextLayout(ligature.f0);
	BOOL shaped=joined && CTLineGetGlyphCount((CTLineRef)[joined->lines objectAtIndex:0])==1;
	textLayoutClose(ligature.f0); textFontClose(serif.f0);
	if (!shaped) { return "text: default shaping did not apply ligatures"; }
	meh_ret_textLayoutOpen opened={0};
	textLayoutOpen(font,"office AV العربية 日本語 😀",0,0,&opened);
	if (opened.f1) { return opened.f1; }
	MehTextLayout *layout=mehTextLayout(opened.f0);
	CTLineRef line=(CTLineRef)[layout->lines objectAtIndex:0];
	BOOL bidi=NO,fallback=NO;
	for (id run in (NSArray *)CTLineGetGlyphRuns(line)) {
		if (CTRunGetStatus((CTRunRef)run)&kCTRunStatusRightToLeft) { bidi=YES; }
		CTFontRef face=(CTFontRef)CFDictionaryGetValue(CTRunGetAttributes((CTRunRef)run),kCTFontAttributeName);
		if (face && !CFEqual(face,layout->font->face)) { fallback=YES; }
	}
	textLayoutClose(opened.f0);
	if (!bidi || !fallback) { return "text: Unicode shaping did not preserve bidi and fallback runs"; }
	textLayoutOpen(font,"😀",0,0,&opened);
	if (opened.f1) { return opened.f1; }
	double red[]={1,0,0,1}; MehTextRaster *raster=nil;
	char *e=[view raster:mehTextLayout(opened.f0) colour:red density:400 result:&raster];
	textLayoutClose(opened.f0); if (e) { return e; }
	NSUInteger bytes=raster->bytes;
	uint8_t *pixels=malloc(bytes); if (!pixels) { return "text: emoji readback allocation failed"; }
	[raster->texture getBytes:pixels bytesPerRow:raster->texture.width*4 fromRegion:MTLRegionMake2D(0,0,raster->texture.width,raster->texture.height) mipmapLevel:0];
	BOOL colourful=NO;
	for (NSUInteger i=0;i<bytes;i+=4) { if (pixels[i+3]>100 && pixels[i+1]>100) { colourful=YES; break; } }
	free(pixels);
	return colourful?NULL:"text: emoji lost intrinsic colour";
}

char *NativeTextChecks(void)
{
	@autoreleasepool {
		char *failure=NULL;
		meh_ret_windowOpen opened={0}; windowOpen("Text GPU checks",320,240,false,&opened);
		if (opened.f1) { return opened.f1; }
		uint64_t h=opened.f0;
		id<MTLTexture> target=nil;
		meh_ret_textFontOpen font={0};
		meh_ret_textLayoutOpen text={0};
		CHECK(canvasOpen(h)==NULL,"open text canvas");
		MehWindowState *s=mehStateForHandle(h); MehCanvasView *view=s->canvas; [s->window orderOut:nil];
		textFontOpen(1,"Helvetica",.1,&font); CHECK(!font.f1,"open readback font");
		textLayoutOpen(font.f0,"H",0,0,&text); CHECK(!text.f1,"shape readback text");
		MehTextLayout *layout=mehTextLayout(text.f0);
		failure=mehTextUnicodeChecks(view,font.f0); if (failure) { goto done; }
		double red[]={1,0,0,1};
		MehTextRaster *raster=nil;
		CHECK([view raster:layout colour:red density:400 result:&raster]==NULL && raster->texture,"rasterise text");
		NSUInteger bytes=raster->texture.width*raster->texture.height*4;
		uint8_t *pixels=malloc(bytes); CHECK(pixels!=NULL,"allocate raster readback");
		[raster->texture getBytes:pixels bytesPerRow:raster->texture.width*4 fromRegion:MTLRegionMake2D(0,0,raster->texture.width,raster->texture.height) mipmapLevel:0];
		NSUInteger solid=0,transparent=0,partial=0,sampleX=0,sampleY=0;
		BOOL valid=YES;
		for (NSUInteger y=0;y<raster->texture.height;y++) {
			for (NSUInteger x=0;x<raster->texture.width;x++) {
				uint8_t *p=pixels+(y*raster->texture.width+x)*4;
				if (!p[3]) { transparent++; continue; }
				valid=valid && p[0]>=250 && p[1]==0 && p[2]==0;
				if (p[3]==255) { solid++; sampleX=x; sampleY=y; } else { partial++; }
				// Raster ink must fit the measured bounds, allowing one antialias pixel.
				double sx=raster->x+x/400.0,sy=raster->y+y/400.0;
				valid=valid && sx>=layout->ink.origin.x-.003 && sx<=CGRectGetMaxX(layout->ink)+.003 && sy>=layout->ink.origin.y-.003 && sy<=CGRectGetMaxY(layout->ink)+.003;
			}
		}
		free(pixels);
		CHECK(valid && solid && transparent && partial,"straight-alpha red ink, antialiasing, transparency and measurement agreement");
		NSUInteger x=round((.1+raster->x)*400+sampleX),y=round((.1+raster->y)*400+sampleY);
		target=mehTestTarget(view,400,300); CHECK(target,"allocate text target");
		canvasBegin(h,0,0,1,1);
		CHECK(canvasText(h,text.f0,.1,.1,1,0,0,1)==NULL,"submit text");
		CHECK(canvasText(h,text.f0,NAN,.1,1,0,0,1)!=NULL,"reject invalid text position");
		CHECK(canvasText(h,text.f0,.1,.1,2,0,0,1)!=NULL,"reject invalid text colour");
		{
			meh_ret_textFontOpen hugeFont={0}; meh_ret_textLayoutOpen hugeText={0};
			textFontOpen(1,"Helvetica",100,&hugeFont); textLayoutOpen(hugeFont.f0,"H",0,0,&hugeText);
			NSMutableArray *pending=object_getIvar(view,class_getInstanceVariable([view class],"_pending"));
			NSUInteger count=[pending count];
			BOOL rejected=canvasText(h,hugeText.f0,.1,.1,1,0,0,1)!=NULL && [pending count]==count;
			textLayoutClose(hugeText.f0); textFontClose(hugeFont.f0);
			CHECK(rejected,"oversized raster fails without changing pending drawing");
		}
		canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render text");
		CHECK(mehTestPixel(target,x,y,255,0,0) && mehTestPixel(target,40,40,0,0,255) && mehTestPixel(target,0,0,0,0,255),"top-left text placement and transparent surroundings");
		NSUInteger *uploads=(NSUInteger *)((char *)view+ivar_getOffset(class_getInstanceVariable([view class],"_textUploads")));
		NSUInteger unchanged=*uploads;
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && *uploads==unchanged,"unchanged retained frame avoids uploads");
		canvasBegin(h,0,0,1,1); canvasText(h,text.f0,.1,.1,1,0,0,1); canvasPresent(h);
		NSUInteger submitted=*uploads;
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && *uploads==submitted,"unchanged newly submitted frame avoids uploads");
		canvasBegin(h,0,0,1,1);
		canvasText(h,text.f0,.1,.1,1,0,0,.5);
		canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehTestPixel(target,x,y,188,0,188),"text opacity uses linear renderer blending");
		canvasBegin(h,0,0,0,1);
		canvasText(h,text.f0,.1,.1,1,0,0,1);
		canvasDraw(h,2,.1,.1,.2,.2,0,0,0,0,1,0,1);
		canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehTestPixel(target,x,y,0,255,0),"later shapes cover text");
		canvasBegin(h,0,0,0,1);
		canvasDraw(h,2,.1,.1,.2,.2,0,0,0,0,1,0,1);
		canvasText(h,text.f0,.1,.1,1,0,0,1);
		textLayoutClose(text.f0); textFontClose(font.f0);
		CHECK(canvasText(h,text.f0,.1,.1,1,0,0,1)!=NULL,"reject closed layout");
		canvasPresent(h);
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && mehTestPixel(target,x,y,255,0,0),"later text covers shapes and snapshots retain closed resources");
		[target release]; target=mehTestTarget(view,800,600);
		unchanged=*uploads;
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && *uploads==unchanged+1,"resizing regenerates density-specific raster");
		CHECK(mehTestPixel(target,x*2,y*2,255,0,0),"resizing preserves scene placement");
		CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && *uploads==unchanged+1,"new density reuses raster");
		CHECK(canvasSetResizeMode(h,1)==NULL && [view renderTo:target drawable:nil]==NULL && [view wait]==NULL,"render retained text in expand mode");
		{
			MehCanvasLayout expanded=[view layoutForWidth:800 height:600];
			double scale=expanded.pixelsPerUnit/400;
			CHECK(mehTestPixel(target,round(x*scale),round(y*scale),255,0,0),"expand mode preserves original size and origin");
			NSUInteger before=*uploads;
			[view viewDidChangeBackingProperties];
			CHECK([view renderTo:target drawable:nil]==NULL && [view wait]==NULL && *uploads==before,"backing refresh at unchanged density reuses text");
		}
		CHECK(canvasSetResizeMode(h,0)==NULL && [view renderTo:target drawable:nil]==NULL && [view wait]==NULL && *uploads<=unchanged+2,"return to cached scale density");
		[s->window orderFront:nil]; mehTestPump(.15); CHECK([view wait]==NULL,"exposure redraw retains closed layout");
		// The retained scene and cache own the layout after its handle was closed.
		failure=mehTextCacheChecks(view,layout); if (failure) { goto done; }
		done:
		textLayoutClose(text.f0); textFontClose(font.f0); [target release]; windowClose(h);
		return failure;
	}
}
