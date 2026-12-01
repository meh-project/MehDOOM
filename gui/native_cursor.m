// Cursor artwork is copied from shared GPU textures only when a cursor is created.
static NSImage *mehRegionImage(id<MTLTexture> texture,NSRect rect,NSSize size)
{
	if (!texture || rect.origin.x<0 || rect.origin.y<0 || rect.size.width<=0 || rect.size.height<=0 || NSMaxX(rect)>texture.width || NSMaxY(rect)>texture.height) { return nil; }
	NSInteger w=rect.size.width,h=rect.size.height;
	NSBitmapImageRep *rep=[[mehClassMessage("NSBitmapImageRep","alloc") initWithBitmapDataPlanes:NULL pixelsWide:w pixelsHigh:h bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bitmapFormat:NSBitmapFormatAlphaNonpremultiplied bytesPerRow:w*4 bitsPerPixel:32] autorelease];
	if (!rep) { return nil; }; [texture getBytes:[rep bitmapData] bytesPerRow:w*4 fromRegion:MTLRegionMake2D(rect.origin.x,rect.origin.y,w,h) mipmapLevel:0];
	NSImage *image=[[mehClassMessage("NSImage","alloc") initWithSize:size] autorelease]; [rep setSize:size]; [image addRepresentation:rep]; return image;
}
static NSMutableDictionary *mehCursors;
static uint64_t mehNextCursor=1;
static const char *mehCursorError="gui: invalid cursor geometry or texture";
@interface MehGUICursor : NSObject {
@public
	NSArray *frames,*durations;
	NSUInteger index;
	NSTimer *timer;
	uint64_t activeGUI;
	double started,total;
	BOOL custom;
}
- (void)tick:(NSTimer *)sender;
- (void)stop;
- (void)activate:(uint64_t)gui;
@end
static MehGUICursor *mehCursor(uint64_t h) { return [mehCursors objectForKey:mehNumber(h)]; }
static void mehCursorVisibility(MehGUIState *gui,BOOL hide)
{
	if (!gui || gui->cursorHidden==hide) { return; }; gui->cursorHidden=hide; if (hide) { [(id)objc_getClass("NSCursor") hide]; } else { [(id)objc_getClass("NSCursor") unhide]; }
}
static void mehRefreshDragImage(MehGUIState *gui);
@interface MehGUIPointerSprite : NSImageView
@end
@implementation MehGUIPointerSprite
- (NSView *)hitTest:(NSPoint)point { (void)point; return nil; }
@end
static void mehRefreshPointerSprite(MehGUIState *gui)
{
	if (!gui) { return; }; NSView *canvas=mehGUIView(gui); NSWindow *window=canvas.window; MehGUICursor *cursor=mehCursor(gui->cursor);
	BOOL show=gui->softwareCursor && cursor && cursor->custom && gui->pointerInside && [window isVisible] && ![window isMiniaturized] && ![NSApp isHidden] && !gui->closed;
	if (!show) { [gui->pointerSprite setHidden:YES]; if (!gui->dragSource) { mehCursorVisibility(gui,NO); }; return; }
	if (!gui->pointerSprite) { gui->pointerSprite=[mehClassMessage("MehGUIPointerSprite","alloc") initWithFrame:NSZeroRect]; [gui->pointerSprite setWantsLayer:YES]; [gui->pointerSprite setImageScaling:NSImageScaleAxesIndependently]; }
	// Keep the pointer above the ghost when native tracking adds its overlay.
	if ([canvas.subviews lastObject]!=gui->pointerSprite) { [canvas addSubview:gui->pointerSprite positioned:NSWindowAbove relativeTo:nil]; }
	NSCursor *frame=[cursor->frames objectAtIndex:cursor->index]; NSImage *image=frame.image; NSPoint hotspot=frame.hotSpot;
	[gui->pointerSprite setFrame:NSMakeRect(gui->pointerPoint.x-hotspot.x,gui->pointerPoint.y-hotspot.y,image.size.width,image.size.height)]; [gui->pointerSprite setImage:image]; [gui->pointerSprite setHidden:NO]; mehCursorVisibility(gui,YES);
}
@implementation MehGUICursor
- (void)stop { [timer invalidate]; [timer release]; timer=nil; activeGUI=0; }
- (void)tick:(NSTimer *)sender
{
	(void)sender; MehGUIState *gui=mehGUI(activeGUI); NSWindow *window=[mehGUIView(gui) window];
	if (!gui || gui->closed || ![window isVisible] || [window isMiniaturized] || [NSApp isHidden]) { [self stop]; return; }
	double phase=fmod(MonotonicTime()-started,total),end=0; NSUInteger next=0;
	for (NSNumber *duration in durations) { end+=[duration doubleValue]; if (phase<end) { break; }; next++; }; next=MIN(next,[frames count]-1);
	if (next!=index) { index=next; if (!gui->softwareCursor) { [[mehGUIView(gui) window] invalidateCursorRectsForView:mehGUIView(gui)]; }; if (gui->dragSource) { mehRefreshDragImage(gui); } else if (!gui->softwareCursor) { [(NSCursor *)[frames objectAtIndex:index] set]; }; mehRefreshPointerSprite(gui); }
}
- (void)activate:(uint64_t)gui
{
	[self stop]; activeGUI=gui; index=0; started=MonotonicTime(); if (!mehGUI(gui)->softwareCursor) { [(NSCursor *)[frames firstObject] set]; }
	if ([frames count]>1) { timer=[[(id)objc_getClass("NSTimer") timerWithTimeInterval:1.0/120.0 target:self selector:@selector(tick:) userInfo:nil repeats:YES] retain]; [mehClassMessage("NSRunLoop","mainRunLoop") addTimer:timer forMode:NSRunLoopCommonModes]; }
}
- (void)dealloc { [self stop]; [frames release]; [durations release]; [super dealloc]; }
@end
static uint64_t mehStoreCursor(MehGUICursor *cursor)
{
	if (!mehCursors) { mehCursors=[mehClassMessage("NSMutableDictionary","alloc") init]; }; uint64_t handle=mehNextCursor++; [mehCursors setObject:cursor forKey:mehNumber(handle)]; return handle;
}
uint64_t guiCursorPreset(int64_t role)
{
	@autoreleasepool {
		SEL selectors[]={@selector(arrowCursor),@selector(pointingHandCursor),@selector(openHandCursor),@selector(closedHandCursor),@selector(dragCopyCursor),@selector(operationNotAllowedCursor),@selector(IBeamCursor),@selector(crosshairCursor),@selector(resizeLeftRightCursor),@selector(resizeUpDownCursor)};
		if (role<0 || role>=10) { return 0; }; NSCursor *native=((id(*)(id,SEL))objc_msgSend)((id)objc_getClass("NSCursor"),selectors[role]);
		MehGUICursor *cursor=[[mehClassMessage("MehGUICursor","alloc") init] autorelease]; cursor->frames=[[(id)objc_getClass("NSArray") arrayWithObject:native] retain]; return mehStoreCursor(cursor);
	}
}
uint64_t guiCursorCreate(uint64_t canvas,meh_list *textures,meh_list *geometry,meh_list *durations,double width,double height,double hx,double hy)
{
	@autoreleasepool {
		if (@available(macOS 26.0,*)) {
			MehCanvasView *view=mehCanvas(canvas); if (!view || !textures || !geometry || !durations || textures->length<=0 || textures->length>4096 || geometry->length!=textures->length*4 || durations->length!=textures->length || !isfinite(width) || !isfinite(height) || width<=0 || height<=0 || width>1024 || height>1024 || !isfinite(hx) || !isfinite(hy) || hx<0 || hy<0 || hx>=width || hy>=height) { return 0; }
			NSMutableArray *frames=mehClassMessage("NSMutableArray","array"),*times=mehClassMessage("NSMutableArray","array"); double total=0;
			for (int64_t i=0;i<textures->length;i++) {
				double *g=(double *)geometry->items+i*4,d=((double *)durations->items)[i];
				for (int j=0;j<4;j++) { if (!isfinite(g[j]) || floor(g[j])!=g[j]) { return 0; } }
				if (!isfinite(d) || d<=0 || !isfinite(total+d) || total+d<=total) { return 0; }; total+=d;
				NSImage *image=mehRegionImage([view texture:((uint64_t *)textures->items)[i]],NSMakeRect(g[0],g[1],g[2],g[3]),NSMakeSize(width,height)); if (!image) { return 0; }
				NSCursor *frame=[[mehClassMessage("NSCursor","alloc") initWithImage:image hotSpot:NSMakePoint(hx,hy)] autorelease]; if (!frame) { return 0; }; [frames addObject:frame]; [times addObject:[(id)objc_getClass("NSNumber") numberWithDouble:d]];
			}
			MehGUICursor *cursor=[[mehClassMessage("MehGUICursor","alloc") init] autorelease]; cursor->frames=[frames copy]; cursor->durations=[times copy]; cursor->total=total; cursor->custom=YES; return mehStoreCursor(cursor);
		}
		return 0;
	}
}
char *guiCursorError(void) { return (char *)mehCursorError; }
void guiCursorSet(uint64_t h,uint64_t cursor)
{
	@autoreleasepool {
		MehGUIState *gui=mehGUI(h); if (!gui || gui->closed) { return; }; MehGUICursor *next=mehCursor(cursor);
		if (gui->cursor==cursor && (!next || next->activeGUI==h)) { if (gui->dragSource) { mehRefreshDragImage(gui); } else if (gui->softwareCursor) { mehRefreshPointerSprite(gui); }; return; }; [mehCursor(gui->cursor) stop]; gui->cursor=cursor;
		NSWindow *window=[mehGUIView(gui) window]; BOOL visible=[window isVisible] && ![window isMiniaturized] && ![NSApp isHidden]; if (next && visible) { [next activate:h]; } else { [[(id)objc_getClass("NSCursor") arrowCursor] set]; }
		[[mehGUIView(gui) window] invalidateCursorRectsForView:mehGUIView(gui)]; if (gui->dragSource) { mehRefreshDragImage(gui); } else { mehRefreshPointerSprite(gui); }
	}
}
void guiCursorClose(uint64_t h)
{
	@autoreleasepool { for (MehGUIState *gui in [mehGUIs allValues]) { if (gui->cursor==h) { guiCursorSet(gui->handle,0); } }; [mehCursor(h) stop]; [mehCursors removeObjectForKey:mehNumber(h)]; }
}
static void mehCloseGUICursor(MehGUIState *gui)
{
	[mehCursor(gui->cursor) stop]; [gui->pointerSprite setHidden:YES]; mehCursorVisibility(gui,NO);
}

static void mehResumeGUICursor(MehGUIState *gui)
{
	if (gui && !gui->closed) { [mehCursor(gui->cursor) activate:gui->handle]; }
}

@implementation MehCanvasView (MehGUICursorRects)
- (void)resetCursorRects
{
	MehGUIState *chosen=nil; for (MehGUIState *gui in [mehGUIs allValues]) { if (!gui->closed && mehGUIView(gui)==self && (!chosen || gui->handle>chosen->handle)) { chosen=gui; } }
	MehGUICursor *cursor=chosen?mehCursor(chosen->cursor):nil; NSCursor *frame=cursor && !chosen->softwareCursor?[cursor->frames objectAtIndex:cursor->index]:[(id)objc_getClass("NSCursor") arrowCursor]; [self addCursorRect:self.bounds cursor:frame];
}
@end

void guiCursorPosition(uint64_t h,double x,double y)
{
	MehGUIState *gui=mehGUI(h); if (!gui || !isfinite(x) || !isfinite(y)) { return; }; gui->pointerPoint=NSMakePoint(x,y); gui->pointerInside=NSPointInRect(gui->pointerPoint,mehGUIView(gui).bounds); mehRefreshPointerSprite(gui);
}
void guiCursorSoftware(uint64_t h,bool software)
{
	MehGUIState *gui=mehGUI(h); if (!gui || gui->softwareCursor==software) { return; }; gui->softwareCursor=software; [[mehGUIView(gui) window] invalidateCursorRectsForView:mehGUIView(gui)]; if (gui->dragSource) { mehRefreshDragImage(gui); } else { mehRefreshPointerSprite(gui); }
}
