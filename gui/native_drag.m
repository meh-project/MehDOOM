#import <QuartzCore/CATransaction.h>

// Native drag routing copies a boxed interface from a borrowed Meh list. Its table has
// a destructor at slot zero and Route at slot one, as defined by the Meh bridge.
extern void mehDragRetain(void *object) __asm__("_mehfn.retain");
typedef int64_t (*MehDragRoute)(void *,int64_t,double,double,int64_t);
#if defined(__aarch64__)
// Meh reserves x28 for stack checks, whereas AppKit may keep native callback
// state there. Disable Meh stack checks across this synchronous native entry
// (foreign frames cannot be relocated), then restore the caller's x28.
__attribute__((naked,noinline)) static int64_t mehCallDragRouter(MehDragRoute route,void *object,int64_t kind,double x,double y,int64_t operations)
{
	__asm__ volatile(
		"sub sp, sp, #80\n"
		"stp x29, x30, [sp, #64]\n"
		"add x29, sp, #64\n"
		"str x28, [sp, #48]\n"
		"stp x0, x1, [sp]\n"
		"stp x2, x3, [sp, #16]\n"
		"stp d0, d1, [sp, #32]\n"
		"mov x28, xzr\n"
		"mov x0, x1\n"
		"bl _mehfn.retain\n"
		"ldp x9, x0, [sp]\n"
		"ldp x1, x2, [sp, #16]\n"
		"ldp d0, d1, [sp, #32]\n"
		"blr x9\n"
		"ldr x28, [sp, #48]\n"
		"ldp x29, x30, [sp, #64]\n"
		"add sp, sp, #80\n"
		"ret\n");
}
#else
static int64_t mehCallDragRouter(MehDragRoute route,void *object,int64_t kind,double x,double y,int64_t operations)
{
	mehDragRetain(object); return route(object,kind,x,y,operations);
}
#endif
static int64_t mehRouteDrag(MehGUIState *gui,int64_t kind,NSPoint point,int64_t operations)
{
	if (!gui || gui->closed || !gui->dragRouter.data || !gui->dragRouter.itab) { return 0; }
	MehDragRoute route=((void **)gui->dragRouter.itab)[1];
	int64_t result=mehCallDragRouter(route,gui->dragRouter.data,kind,point.x,point.y,operations); mehGUIPost(gui); return result;
}
static int64_t mehDragOperations(NSDragOperation operations) { return ((operations&NSDragOperationCopy)?1:0)|((operations&NSDragOperationMove)?2:0); }
static NSDragOperation mehNativeOperations(int64_t operations) { return ((operations&1)?NSDragOperationCopy:0)|((operations&2)?NSDragOperationMove:0); }
static NSMutableDictionary *mehNativeSources;
@interface MehGUIDragSource : NSObject <NSDraggingSource> {
@public
	uint64_t guiHandle;
	int64_t operations;
	BOOL cancelled;
	NSDraggingSession *session;
	NSPoint location;
	BOOL inside;
	BOOL pending,updating,artworkValid,artworkInside,artworkSoftware;
	NSImage *artworkPreview;
	NSCursor *artworkCursor;
}
- (void)refreshArtwork;
- (void)discardArtwork;
@end
// AppKit tracks native drags in its own run loop. A canvas sublayer keeps the
// source snapshot visible without re-entering Meh or resubmitting the scene.
@interface MehGUIDragGhost : NSImageView
@end
@implementation MehGUIDragGhost
- (NSView *)hitTest:(NSPoint)point { (void)point; return nil; }
@end
static void mehClearDragGhost(MehGUIState *gui)
{
	if (!gui) { return; }; [gui->dragGhost removeFromSuperview]; [gui->dragGhost release]; gui->dragGhost=nil;
}
static void mehPositionDragGhost(MehGUIState *gui,MehGUIDragSource *source)
{
	BOOL visible=source && source->inside && !source->cancelled && gui->dragPreview;
	if (!visible) { [gui->dragGhost setHidden:YES]; return; }
	if (!gui->dragGhost) {
		gui->dragGhost=[mehClassMessage("MehGUIDragGhost","alloc") initWithFrame:NSZeroRect]; [gui->dragGhost setWantsLayer:YES]; [gui->dragGhost setImageScaling:NSImageScaleAxesIndependently]; [mehGUIView(gui) addSubview:gui->dragGhost];
	}
	[(id)objc_getClass("CATransaction") begin]; [(id)objc_getClass("CATransaction") setDisableActions:YES];
	[gui->dragGhost setFrame:NSMakeRect(source->location.x-gui->grabOffset.x,source->location.y-gui->grabOffset.y,gui->previewSize.width,gui->previewSize.height)]; [gui->dragGhost setImage:gui->dragPreview]; [gui->dragGhost setHidden:NO]; [(id)objc_getClass("CATransaction") commit];
}
static void mehConfigureDragItem(MehGUIState *gui,MehGUIDragSource *source,NSDraggingItem *item,BOOL custom)
{
	NSImage *preview=gui->dragPreview; if (!preview) { return; }
	MehGUICursor *cursor=mehCursor(gui->cursor); NSCursor *frame=custom?[cursor->frames objectAtIndex:cursor->index]:nil;
	NSPoint grab=gui->grabOffset; NSSize size=gui->previewSize; NSImage *pointer=[frame image]; NSPoint hotspot=[frame hotSpot];
	BOOL inside=source->inside && !source->cancelled,software=gui->softwareCursor; item.imageComponentsProvider=^NSArray *{
		NSDraggingImageComponent *ghost=[(id)objc_getClass("NSDraggingImageComponent") draggingImageComponentWithKey:NSDraggingImageComponentIconKey]; ghost.contents=preview; ghost.frame=NSMakeRect(0,0,size.width,size.height);
		if (!inside) { return [(id)objc_getClass("NSArray") arrayWithObject:ghost]; }; if (!pointer || software) { return [(id)objc_getClass("NSArray") array]; }
		NSDraggingImageComponent *art=[(id)objc_getClass("NSDraggingImageComponent") draggingImageComponentWithKey:@"gooey.pointer"]; art.contents=pointer; art.frame=NSMakeRect(grab.x-hotspot.x,grab.y-hotspot.y,pointer.size.width,pointer.size.height);
		return [(id)objc_getClass("NSArray") arrayWithObject:art];
	};
}
static void mehRefreshDragImage(MehGUIState *gui)
{
	if (!gui) { return; }
	MehGUIDragSource *source=gui->dragSource; if (!source || source->cancelled || gui->closed) { [gui->dragGhost setHidden:YES]; [gui->pointerSprite setHidden:YES]; mehCursorVisibility(gui,NO); return; }
	MehGUICursor *cursor=mehCursor(gui->cursor); BOOL custom=source->inside && cursor && cursor->custom && !source->cancelled;
	gui->pointerPoint=source->location; gui->pointerInside=source->inside; mehPositionDragGhost(gui,source); mehRefreshPointerSprite(gui); mehCursorVisibility(gui,custom);
	NSCursor *frame=custom && !gui->softwareCursor?[cursor->frames objectAtIndex:cursor->index]:nil;
	if (source->artworkValid && source->artworkPreview==gui->dragPreview && source->artworkCursor==frame && source->artworkInside==source->inside && source->artworkSoftware==gui->softwareCursor) { return; }
	// Leave AppKit's source/destination callbacks before touching live items.
	if (!source->pending) { source->pending=YES; [source performSelector:@selector(refreshArtwork) withObject:nil afterDelay:0 inModes:[(id)objc_getClass("NSArray") arrayWithObject:NSRunLoopCommonModes]]; }
}
@implementation MehGUIDragSource
- (void)discardArtwork
{
	[(id)objc_getClass("NSObject") cancelPreviousPerformRequestsWithTarget:self selector:@selector(refreshArtwork) object:nil]; pending=NO;
}
- (void)refreshArtwork
{
	pending=NO; MehGUIState *gui=[[mehGUI(guiHandle) retain] autorelease];
	if (updating || cancelled || !session || !gui || gui->closed || gui->dragSource!=self) { return; }
	MehGUICursor *cursor=mehCursor(gui->cursor); BOOL custom=inside && cursor && cursor->custom;
	artworkValid=YES; artworkPreview=gui->dragPreview; artworkCursor=custom && !gui->softwareCursor?[cursor->frames objectAtIndex:cursor->index]:nil; artworkInside=inside; artworkSoftware=gui->softwareCursor;
	updating=YES;
	@try {
		// AppKit owns movement and the original items; only replace live artwork.
		[session enumerateDraggingItemsWithOptions:0 forView:mehGUIView(gui) classes:[(id)objc_getClass("NSArray") arrayWithObject:objc_getClass("NSPasteboardItem")] searchOptions:[(id)objc_getClass("NSDictionary") dictionary] usingBlock:^(NSDraggingItem *item,NSInteger index,BOOL *stop) {
			if (cancelled || gui->closed || gui->dragSource!=self) { *stop=YES; return; }
			if (index==0) { mehConfigureDragItem(gui,self,item,custom); }
		}];
	} @finally { updating=NO; }
	if (gui->dragSource==self && !cancelled && !gui->closed) { mehRefreshDragImage(gui); }
}
- (void)draggingSession:(NSDraggingSession *)draggingSession willBeginAtPoint:(NSPoint)screen
{
	session=draggingSession; [self draggingSession:draggingSession movedToPoint:screen];
}

- (void)draggingSession:(NSDraggingSession *)draggingSession movedToPoint:(NSPoint)screen
{
	(void)draggingSession; MehGUIState *gui=mehGUI(guiHandle); NSView *canvas=mehGUIView(gui); if (!canvas || gui->closed || cancelled || gui->dragSource!=self) { return; }
	location=[canvas convertPoint:[[canvas window] convertPointFromScreen:screen] fromView:nil]; inside=NSPointInRect(location,[canvas bounds]); mehRefreshDragImage(gui);
}


- (NSDragOperation)draggingSession:(NSDraggingSession *)draggingSession sourceOperationMaskForDraggingContext:(NSDraggingContext)context { (void)draggingSession; (void)context; return cancelled?NSDragOperationNone:mehNativeOperations(operations); }
- (BOOL)ignoreModifierKeysForDraggingSession:(NSDraggingSession *)draggingSession { (void)draggingSession; return NO; }
- (void)draggingSession:(NSDraggingSession *)draggingSession endedAtPoint:(NSPoint)screen operation:(NSDragOperation)operation
{
	(void)draggingSession; (void)screen; [self discardArtwork]; session=nil; MehGUIState *gui=mehGUI(guiHandle); if (gui && gui->dragSource==self) { mehClearDragGhost(gui); [gui->pointerSprite setHidden:YES]; mehCursorVisibility(gui,NO); gui->dragSource=nil; [gui->dragPreview release]; gui->dragPreview=nil; mehRouteDrag(gui,5,NSZeroPoint,cancelled?0:mehDragOperations(operation)); }
	[mehNativeSources removeObjectForKey:mehNumber(guiHandle)];
}
@end
static void mehCancelNativeDrag(MehGUIState *gui)
{
	MehGUIDragSource *source=gui?gui->dragSource:nil; if (!source || source->cancelled) { return; }; source->cancelled=YES; [source discardArtwork]; mehClearDragGhost(gui); [gui->pointerSprite setHidden:YES]; mehCursorVisibility(gui,NO);
	NSEvent *escape=[(id)objc_getClass("NSEvent") keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:MonotonicTime() windowNumber:[mehGUIView(gui) window].windowNumber context:nil characters:@"\033" charactersIgnoringModifiers:@"\033" isARepeat:NO keyCode:53];
	[NSApp postEvent:escape atStart:YES];
}
void guiDragRouter(uint64_t h,meh_list *routers)
{
	MehGUIState *gui=mehGUI(h); if (!gui) { return; }; gui->dragRouter=(routers && routers->length==1)?*((meh_interface **)routers->items)[0]:(meh_interface){0}; [mehGUIView(gui) registerForDraggedTypes:[(id)objc_getClass("NSArray") arrayWithObjects:NSPasteboardTypeString,NSPasteboardTypeFileURL,nil]];
}
static NSArray *mehDragItems(NSString *text,NSArray *files,char **error)
{
	NSMutableArray *items=mehClassMessage("NSMutableArray","array");
	if ([text length]) { NSPasteboardItem *item=[[mehClassMessage("NSPasteboardItem","alloc") init] autorelease]; [item setString:text forType:NSPasteboardTypeString]; [items addObject:item]; }
	for (NSString *path in files) {
		if (![path isAbsolutePath] || ![mehClassMessage("NSFileManager","defaultManager") fileExistsAtPath:path]) { *error="gui: dragging requires existing absolute file paths"; return nil; }
		NSURL *url=[(id)objc_getClass("NSURL") fileURLWithPath:path]; NSPasteboardItem *item=[[mehClassMessage("NSPasteboardItem","alloc") init] autorelease]; [item setString:[url absoluteString] forType:NSPasteboardTypeFileURL]; [items addObject:item];
	}; return items;
}
char *guiDragBegin(uint64_t h,uint64_t widget,char *text,meh_list *files,int64_t operations,double timestamp)
{
	(void)widget;
	@autoreleasepool {
		MehGUIState *gui=mehGUI(h); NSView *canvas=mehGUIView(gui); if (!canvas) { return "gui: drag requires an open GUI"; }
		NSMutableArray *paths=mehClassMessage("NSMutableArray","array"); if (files) { for (int64_t i=0;i<files->length;i++) { meh_str *path=((meh_str **)files->items)[i]; NSString *value=path?mehString(path->data):nil; if (!value) { return "gui: invalid drag file path"; }; [paths addObject:value]; } }
		char *error=NULL; NSArray *writers=mehDragItems(mehString(text),paths,&error); if (error) { return error; }; if (![writers count]) { return NULL; }
		MehWindowState *window=mehStateForHandle(gui->windowHandle); NSEvent *event=window->pointerEvent;
		if (!event || timestamp<=0 || fabs([event timestamp]-timestamp)>0.00001 || [event type]!=NSEventTypeLeftMouseDragged) { return NULL; }
		if (gui->dragSource) { return "gui: native drag already active"; }
		NSMutableArray *items=mehClassMessage("NSMutableArray","array"); NSPoint point=[canvas convertPoint:[event locationInWindow] fromView:nil];
		NSImage *preview=gui->dragPreview;
		if (!preview) {
			NSLog(@"gooey: drag snapshot unavailable; using text preview");
			preview=[[mehClassMessage("NSImage","alloc") initWithSize:NSMakeSize(180,28)] autorelease]; [preview lockFocus]; [[(id)objc_getClass("NSColor") windowBackgroundColor] setFill]; NSRectFill(NSMakeRect(0,0,180,28));
			NSMutableDictionary *attributes=mehClassMessage("NSMutableDictionary","dictionary"); [attributes setObject:[(id)objc_getClass("NSFont") systemFontOfSize:14] forKey:NSFontAttributeName]; [attributes setObject:[(id)objc_getClass("NSColor") labelColor] forKey:NSForegroundColorAttributeName]; NSString *caption=[mehString(text) length]?mehString(text):[paths firstObject]; [caption drawInRect:NSMakeRect(6,4,168,20) withAttributes:attributes]; [preview unlockFocus]; gui->dragPreview=[preview retain]; gui->previewSize=preview.size; gui->grabOffset=NSZeroPoint;
		}
		BOOL first=YES; for (NSPasteboardItem *writer in writers) { NSDraggingItem *item=[[mehClassMessage("NSDraggingItem","alloc") initWithPasteboardWriter:writer] autorelease]; [item setDraggingFrame:NSMakeRect(point.x-gui->grabOffset.x,point.y-gui->grabOffset.y,gui->previewSize.width,gui->previewSize.height) contents:first?preview:nil]; [items addObject:item]; first=NO; }

		MehGUIDragSource *source=[[mehClassMessage("MehGUIDragSource","alloc") init] autorelease]; source->guiHandle=h; source->operations=operations; source->location=point; source->inside=YES; if (!mehNativeSources) { mehNativeSources=[mehClassMessage("NSMutableDictionary","alloc") init]; }; [mehNativeSources setObject:source forKey:mehNumber(h)]; gui->dragSource=source;
		mehPositionDragGhost(gui,source); mehConfigureDragItem(gui,source,[items firstObject],(mehCursor(gui->cursor) && mehCursor(gui->cursor)->custom));
		NSDraggingSession *session=[canvas beginDraggingSessionWithItems:items event:event source:source]; if (gui->dragSource!=source) { return NULL; }; source->session=session; if (!session) { [source discardArtwork]; mehClearDragGhost(gui); mehCursorVisibility(gui,NO); gui->dragSource=nil; [mehNativeSources removeObjectForKey:mehNumber(h)]; return "gui: could not start native dragging session"; }; [session setDraggingFormation:NSDraggingFormationNone]; [session setAnimatesToStartingPositionsOnCancelOrFail:YES]; mehRefreshDragImage(gui); return NULL;
	}
}
bool guiDragActive(uint64_t h) { MehGUIState *gui=mehGUI(h); return gui && gui->dragSource!=nil; }
void guiDragCancel(uint64_t h) { @autoreleasepool { mehCancelNativeDrag(mehGUI(h)); } }
char *guiDragText(uint64_t h) { MehGUIState *gui=mehGUI(h); return gui?(char *)[gui->dropText UTF8String]:""; }
int64_t guiDragFileCount(uint64_t h) { MehGUIState *gui=mehGUI(h); return gui?[gui->dropFiles count]:0; }
char *guiDragFile(uint64_t h,int64_t index) { MehGUIState *gui=mehGUI(h); return gui && index>=0 && index<[gui->dropFiles count]?(char *)[[gui->dropFiles objectAtIndex:index] UTF8String]:""; }
bool guiDragLocal(uint64_t h) { MehGUIState *gui=mehGUI(h); return gui && gui->dropSource==h; }
double guiDragScene(uint64_t h,double coordinate,int64_t axis)
{
	if (@available(macOS 26.0,*)) { MehCanvasView *canvas=mehGUICanvas(mehGUI(h)); if (!canvas) { return 0; }; CGSize pixels=[canvas pixelSize]; MehCanvasLayout layout=[canvas layoutForWidth:pixels.width height:pixels.height]; return (coordinate*[[canvas window] backingScaleFactor]-(axis?layout.offsetY:layout.offsetX))/layout.pixelsPerUnit; }
	return 0;
}
static void mehPrepareDrop(MehGUIState *gui,NSPasteboard *board,uint64_t source)
{
	NSString *text=[board stringForType:NSPasteboardTypeString]; NSMutableArray *files=mehClassMessage("NSMutableArray","array");
	for (NSPasteboardItem *item in [board pasteboardItems]) { NSString *value=[item stringForType:NSPasteboardTypeFileURL]; if (!value) { continue; }; NSURL *url=[(id)objc_getClass("NSURL") URLWithString:value]; if ([url isFileURL] && [mehClassMessage("NSFileManager","defaultManager") fileExistsAtPath:[url path]]) { [files addObject:[url path]]; } }
	[gui->dropText release]; gui->dropText=[(text?:@"") copy]; [gui->dropFiles release]; gui->dropFiles=[files copy]; gui->dropSource=source;
}
static MehGUIState *mehDragDestination(NSView *canvas,id<NSDraggingInfo> sender,NSPoint *point)
{
	*point=[canvas convertPoint:[sender draggingLocation] fromView:nil]; id source=[sender draggingSource]; uint64_t local=[source isKindOfClass:objc_getClass("MehGUIDragSource")]?((MehGUIDragSource *)source)->guiHandle:0;
	MehGUIState *chosen=nil; uint64_t acceptedID=0;
	for (MehGUIState *gui in [mehGUIs allValues]) {
		if (mehGUIView(gui)!=canvas || !gui->dragRouter.data) { continue; }; mehPrepareDrop(gui,[sender draggingPasteboard],local);
		if (!acceptedID && (!chosen || gui->handle>chosen->handle)) { chosen=gui; }
		int64_t accepted=mehRouteDrag(gui,8,*point,mehDragOperations([sender draggingSourceOperationMask])); if (accepted && gui->handle>acceptedID) { chosen=gui; acceptedID=gui->handle; }
	}; return chosen;
}
@implementation MehCanvasView (MehGUIDragging)
- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)sender { NSPoint point; MehGUIState *gui=mehDragDestination(self,sender,&point); return mehNativeOperations(mehRouteDrag(gui,1,point,mehDragOperations([sender draggingSourceOperationMask]))); }
- (NSDragOperation)draggingUpdated:(id<NSDraggingInfo>)sender { return [self draggingEntered:sender]; }
- (void)draggingExited:(id<NSDraggingInfo>)sender { id source=[sender draggingSource]; if ([source isKindOfClass:objc_getClass("MehGUIDragSource")]) { MehGUIState *origin=mehGUI(((MehGUIDragSource *)source)->guiHandle); ((MehGUIDragSource *)source)->inside=NO; mehRefreshDragImage(origin); }; for (MehGUIState *gui in [mehGUIs allValues]) { if (mehGUIView(gui)==self) { mehRouteDrag(gui,2,NSZeroPoint,0); } } }
- (BOOL)prepareForDragOperation:(id<NSDraggingInfo>)sender { return [self draggingEntered:sender]!=NSDragOperationNone; }
- (BOOL)performDragOperation:(id<NSDraggingInfo>)sender { NSPoint point; MehGUIState *gui=mehDragDestination(self,sender,&point); return mehRouteDrag(gui,3,point,mehDragOperations([sender draggingSourceOperationMask]))!=0; }
@end

uint64_t guiDragModifiers(void) { return [[NSApp currentEvent] modifierFlags]; }

void guiDragPreview(uint64_t h,uint64_t texture,double width,double height,double grabX,double grabY)
{
	@autoreleasepool {
		MehGUIState *gui=mehGUI(h); if (!gui) { return; }; [gui->dragPreview release]; gui->dragPreview=nil;
		if (@available(macOS 26.0,*)) {
			id<MTLTexture> pixels=[mehGUICanvas(gui) texture:texture]; NSImage *image=mehRegionImage(pixels,NSMakeRect(0,0,pixels.width,pixels.height),NSMakeSize(width,height)); if (!image) { return; }
			NSImage *faded=[[mehClassMessage("NSImage","alloc") initWithSize:image.size] autorelease]; [faded lockFocus]; [image drawAtPoint:NSZeroPoint fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:0.65]; [faded unlockFocus]; gui->dragPreview=[faded retain]; gui->previewSize=image.size; gui->grabOffset=NSMakePoint(grabX,grabY);
		}
	}
}
