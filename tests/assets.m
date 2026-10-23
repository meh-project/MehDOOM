#include "gui_paint.m"
bool NativeSoftwarePointer(uint64_t h,uint64_t cursor)
{
	MehGUIState *gui=mehGUI(h); guiCursorSoftware(h,true); guiCursorPosition(h,75,65); guiCursorSet(h,cursor);
	BOOL placed=gui->cursorHidden && !gui->pointerSprite.hidden && gui->pointerSprite.image && gui->pointerSprite.frame.origin.x==74 && gui->pointerSprite.frame.origin.y==64 && gui->pointerSprite.frame.size.width==32;
	NSImageView *sprite=gui->pointerSprite; for (int i=0;i<100;i++) { guiCursorSet(h,cursor); }; BOOL stable=gui->pointerSprite==sprite && gui->cursorHidden;
	guiCursorPosition(h,-1,65); BOOL exited=!gui->cursorHidden && gui->pointerSprite.hidden;
	guiCursorPosition(h,75,65); BOOL returned=gui->cursorHidden && !gui->pointerSprite.hidden;
	guiCursorSoftware(h,false); BOOL restored=!gui->cursorHidden && gui->pointerSprite.hidden;
	return placed && stable && exited && returned && restored;
}
bool NativePointerTimestamp(uint64_t h)
{
	MehGUIState *gui=mehGUI(h); MehWindowState *state=mehStateForHandle(gui->windowHandle);
	NSEvent *event=[(id)objc_getClass("NSEvent") mouseEventWithType:NSEventTypeLeftMouseDragged location:NSMakePoint(75,65) modifierFlags:0 timestamp:123.5 windowNumber:state->window.windowNumber context:nil eventNumber:1 clickCount:1 pressure:1];
	Event routed=mehEventFromNative(event); return state->window.acceptsMouseMovedEvents && routed.Kind==1 && routed.Timestamp==123.5;
}
bool NativeCursorGeometry(uint64_t h,double width,double height,double x,double y,int64_t frames)
{
	MehGUICursor *cursor=mehCursor(h); NSCursor *first=[cursor->frames firstObject]; return cursor && [cursor->frames count]==frames && [first image].size.width==width && [first image].size.height==height && first.hotSpot.x==x && first.hotSpot.y==y;
}
bool NativeCursorAnimation(uint64_t guiHandle,uint64_t handle)
{
	MehGUIState *gui=mehGUI(guiHandle); MehGUICursor *cursor=mehCursor(handle); if (!gui || !cursor || [cursor->frames count]!=2) { return false; }
	guiCursorSet(guiHandle,handle); NSTimer *timer=cursor->timer; guiCursorSet(guiHandle,handle); BOOL stable=timer && cursor->timer==timer; [[(id)objc_getClass("NSCursor") arrowCursor] set]; [mehGUIView(gui) discardCursorRects]; [mehGUIView(gui) resetCursorRects]; guiCursorSet(guiHandle,handle); stable=stable && cursor->timer==timer; cursor->started=MonotonicTime()-0.11; [cursor tick:nil]; BOOL advanced=cursor->index==1;
	guiCursorSet(guiHandle,0); return stable && advanced && !cursor->timer && !gui->cursorHidden;
}
bool NativeCursorCleanup(uint64_t guiHandle,uint64_t cursorHandle)
{
	MehGUIState *gui=[[mehGUI(guiHandle) retain] autorelease]; guiCursorSet(guiHandle,cursorHandle); mehCursorVisibility(gui,YES); guiNativeClose(guiHandle); return !mehCursor(cursorHandle)->timer && !gui->cursorHidden;
}
void NativeGUIHidden(uint64_t h,bool hidden)
{
	MehGUIState *gui=mehGUI(h); NSWindow *window=[mehGUIView(gui) window]; if (hidden) { [window orderOut:nil]; } else { [window orderFront:nil]; }; [gui visibilityChanged:nil];
}

// Test the live enumeration contract: production code must never retain initial items.
@interface MehTestDraggingSession : NSObject {
@public
	NSDraggingItem *liveItem;
	NSUInteger enumerations;
	MehGUIState *gui;
	BOOL reenter;
}
@end
@implementation MehTestDraggingSession
- (void)enumerateDraggingItemsWithOptions:(NSDraggingItemEnumerationOptions)options forView:(NSView *)view classes:(NSArray *)classes searchOptions:(NSDictionary *)search usingBlock:(void (^)(NSDraggingItem *,NSInteger,BOOL *))block
{
	(void)options; (void)view; (void)classes; (void)search; BOOL stop=NO; enumerations++; if (reenter) { reenter=NO; MehGUIDragSource *source=gui->dragSource; source->inside=NO; mehRefreshDragImage(gui); [source refreshArtwork]; }; block(liveItem,0,&stop);
}
@end
bool NativeDragArtwork(uint64_t h,uint64_t cursor)
{
	@autoreleasepool {
		MehGUIState *gui=mehGUI(h); if (!gui || !gui->dragPreview) { return false; }
		MehGUIDragSource *source=[[mehClassMessage("MehGUIDragSource","alloc") init] autorelease]; source->guiHandle=h; source->inside=YES; source->location=NSMakePoint(180,140);
		NSPasteboardItem *writer=[[mehClassMessage("NSPasteboardItem","alloc") init] autorelease]; [writer setString:@"Artwork test" forType:NSPasteboardTypeString]; NSDraggingItem *item=[[mehClassMessage("NSDraggingItem","alloc") initWithPasteboardWriter:writer] autorelease]; MehTestDraggingSession *session=[[mehClassMessage("MehTestDraggingSession","alloc") init] autorelease]; session->liveItem=item; [item setDraggingFrame:NSMakeRect(175,135,gui->previewSize.width,gui->previewSize.height) contents:gui->dragPreview]; source->session=(NSDraggingSession *)session; gui->dragSource=source;
		guiCursorSet(h,cursor); mehRefreshDragImage(gui); BOOL deferred=session->enumerations==0 && source->pending; [source discardArtwork]; [source refreshArtwork]; NSArray *components=item.imageComponentsProvider(); NSBitmapImageRep *rep=[(id)objc_getClass("NSBitmapImageRep") imageRepWithData:[gui->dragPreview TIFFRepresentation]]; NSColor *colour=[rep colorAtX:rep.pixelsWide/2 y:rep.pixelsHigh/2]; BOOL opaque=colour.alphaComponent>0.5 && colour.redComponent>0.8; BOOL inside=opaque && session->enumerations>0 && gui->cursorHidden && components.count==1 && gui->dragGhost && !gui->dragGhost.hidden && gui->dragGhost.superview==mehGUIView(gui) && gui->dragGhost.frame.origin.x==175 && gui->dragGhost.image==gui->dragPreview && item.draggingFrame.size.width==gui->previewSize.width;
		NSUInteger before=session->enumerations; NSRect frame=item.draggingFrame; for (int i=0;i<100;i++) { source->location.x+=1; mehRefreshDragImage(gui); }; BOOL coalesced=session->enumerations==before && !source->pending && NSEqualRects(frame,item.draggingFrame);
		source->inside=NO; mehRefreshDragImage(gui); [source discardArtwork]; [source refreshArtwork]; BOOL outside=!gui->cursorHidden && gui->dragGhost.hidden && item.imageComponentsProvider().count==1;
		source->inside=YES; mehRefreshDragImage(gui); [source discardArtwork]; session->gui=gui; session->reenter=YES; before=session->enumerations; [source refreshArtwork]; BOOL guarded=session->enumerations==before+1 && source->pending; [source discardArtwork]; [source refreshArtwork]; source->inside=YES; mehRefreshDragImage(gui); BOOL restored=gui->cursorHidden; source->cancelled=YES; [source discardArtwork]; before=session->enumerations; [source refreshArtwork]; mehRefreshDragImage(gui); BOOL cancelled=session->enumerations==before && !source->pending && !gui->cursorHidden && gui->dragGhost.hidden;
		[source draggingSession:source->session endedAtPoint:NSZeroPoint operation:NSDragOperationNone]; return deferred && coalesced && guarded && inside && outside && restored && cancelled && !gui->cursorHidden && !gui->dragSource && !gui->dragGhost;
	}
}

bool NativeLiveDragPreview(uint64_t h)
{
	@autoreleasepool {
		MehGUIState *gui=mehGUI(h); MehCanvasView *canvas=mehGUIView(gui); MehWindowState *state=gui?mehStateForHandle(gui->windowHandle):NULL; if (!state || !gui->dragPreview) { return false; }
		BOOL software=gui->softwareCursor; guiCursorSoftware(h,true); guiCursorPosition(h,200,160);
		NSPoint point=[canvas convertPoint:NSMakePoint(200,160) toView:nil]; double stamp=MonotonicTime();
		NSEvent *event=[(id)objc_getClass("NSEvent") mouseEventWithType:NSEventTypeLeftMouseDragged location:point modifierFlags:0 timestamp:stamp windowNumber:state->window.windowNumber context:nil eventNumber:1 clickCount:1 pressure:1];
		[state->pointerEvent release]; state->pointerEvent=[event retain];
		// Bound AppKit's tracking even if creation enters a nested event loop.
		NSTimer *cancel=[(id)objc_getClass("NSTimer") timerWithTimeInterval:0.2 repeats:NO block:^(NSTimer *timer) {
			(void)timer; NSEvent *up=[(id)objc_getClass("NSEvent") mouseEventWithType:NSEventTypeLeftMouseUp location:NSMakePoint(-40,-40) modifierFlags:0 timestamp:MonotonicTime() windowNumber:state->window.windowNumber context:nil eventNumber:2 clickCount:1 pressure:0]; [NSApp postEvent:up atStart:YES];
		}]; [mehClassMessage("NSRunLoop","mainRunLoop") addTimer:cancel forMode:NSRunLoopCommonModes];
		Event routed=mehEventFromNative(event); meh_list files={0}; char *error=guiDragBegin(h,0,"Live preview",&files,3,routed.Timestamp); if (error) { [cancel invalidate]; guiCursorSoftware(h,software); return false; }
		MehGUIDragSource *source=gui->dragSource; NSDraggingSession *session=source?source->session:nil; __block BOOL visible=gui->dragGhost && !gui->dragGhost.hidden && gui->dragGhost.frame.size.width>20 && gui->pointerSprite && !gui->pointerSprite.hidden && gui->cursorHidden;
		[session enumerateDraggingItemsWithOptions:0 forView:canvas classes:[(id)objc_getClass("NSArray") arrayWithObject:objc_getClass("NSPasteboardItem")] searchOptions:[(id)objc_getClass("NSDictionary") dictionary] usingBlock:^(NSDraggingItem *item,NSInteger index,BOOL *stop) {
			(void)index; (void)stop; NSArray *components=item.imageComponents; for (NSDraggingImageComponent *component in components) { if ([component.key isEqualToString:NSDraggingImageComponentIconKey]) { NSImage *image=component.contents; NSBitmapImageRep *rep=[(id)objc_getClass("NSBitmapImageRep") imageRepWithData:[image TIFFRepresentation]]; visible=visible && rep && [rep colorAtX:rep.pixelsWide/2 y:rep.pixelsHigh/2].alphaComponent>0.5 && item.draggingFrame.size.width>20; } }
		}];
		double deadline=MonotonicTime()+0.6; while (gui->dragSource && MonotonicTime()<deadline) { mehNextEventUntil(gui->windowHandle,MonotonicTime()+0.02); }
		if (gui->dragSource) { mehCancelNativeDrag(gui); deadline=MonotonicTime()+0.3; while (gui->dragSource && MonotonicTime()<deadline) { mehNextEventUntil(gui->windowHandle,MonotonicTime()+0.02); } }
		[cancel invalidate]; guiCursorSoftware(h,software); mehCursorVisibility(gui,NO); return visible && !gui->dragSource && !gui->dragGhost;
	}
}

void NativeResetDragPreview(uint64_t h,uint64_t texture,double w,double height,double x,double y) { guiDragPreview(h,texture,w,height,x,y); }

// Supply a timestamped native event to GUI.Handle, rather than bypassing startup.
double NativeDragEvent(uint64_t h,double x,double y,bool escape)
{
	MehGUIState *gui=mehGUI(h); MehCanvasView *canvas=mehGUIView(gui); MehWindowState *state=mehStateForHandle(gui->windowHandle);
	double stamp=MonotonicTime(); NSPoint point=[canvas convertPoint:NSMakePoint(x,y) toView:nil];
	NSEvent *event=[(id)objc_getClass("NSEvent") mouseEventWithType:NSEventTypeLeftMouseDragged location:point modifierFlags:0 timestamp:stamp windowNumber:state->window.windowNumber context:nil eventNumber:1 clickCount:1 pressure:1];
	[state->pointerEvent release]; state->pointerEvent=[event retain];
	NSTimer *finish=[(id)objc_getClass("NSTimer") timerWithTimeInterval:0.2 repeats:NO block:^(NSTimer *timer) {
		(void)timer;
		if (escape) { mehCancelNativeDrag(gui); }
		else { NSEvent *up=[(id)objc_getClass("NSEvent") mouseEventWithType:NSEventTypeLeftMouseUp location:point modifierFlags:0 timestamp:MonotonicTime() windowNumber:state->window.windowNumber context:nil eventNumber:2 clickCount:1 pressure:0]; [NSApp postEvent:up atStart:YES]; }
	}]; [mehClassMessage("NSRunLoop","mainRunLoop") addTimer:finish forMode:NSRunLoopCommonModes]; return stamp;
}
@interface MehTestDragInfo : NSObject {
@public
	MehGUIDragSource *source;
	NSPoint point;
}
@end
@implementation MehTestDragInfo
- (NSPoint)draggingLocation { return point; }
- (id)draggingSource { return source; }
- (NSPasteboard *)draggingPasteboard { return source->session.draggingPasteboard; }
- (NSDragOperation)draggingSourceOperationMask { return NSDragOperationCopy|NSDragOperationMove; }
@end
int64_t NativeLocalDragUpdate(uint64_t h,double x,double y)
{
	MehGUIState *gui=mehGUI(h); MehCanvasView *canvas=mehGUIView(gui); MehGUIDragSource *source=gui->dragSource; if (!source) { return -1; }
	MehTestDragInfo *info=[[mehClassMessage("MehTestDragInfo","alloc") init] autorelease]; info->source=source; info->point=[canvas convertPoint:NSMakePoint(x,y) toView:nil];
	[source draggingSession:source->session movedToPoint:[[canvas window] convertPointToScreen:info->point]];
	return mehDragOperations([canvas draggingUpdated:(id<NSDraggingInfo>)info]);
}
bool NativeFinishDrag(uint64_t h)
{
	MehGUIState *gui=mehGUI(h); double deadline=MonotonicTime()+0.8;
	while (gui->dragSource && MonotonicTime()<deadline) { mehNextEventUntil(gui->windowHandle,MonotonicTime()+0.02); }
	return !gui->dragSource && !gui->dragGhost && !gui->cursorHidden;
}
bool NativeDragActive(uint64_t h) { return guiDragActive(h); }
bool NativeDragCursorRestored(uint64_t h) { MehGUIState *gui=mehGUI(h); return gui && !gui->cursorHidden && gui->pointerSprite.hidden; }
