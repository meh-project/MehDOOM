// AppKit input proxies use a fixed internal text scale; the canvas and input
// geometry share the same projection to AppKit points.
static const double mehGUITextScale=64.0;
static const short mehGUIWake=23118;
static uint64_t mehNextGUIHandle=1, mehNextEditorHandle=1;
static NSMutableDictionary *mehGUIs, *mehGUIEditors;
static const char *mehGUIError="gui: native operation failed";
@class MehGUIEditor;

@interface MehGUIState : NSObject {
@public
	uint64_t handle, windowHandle;
	BOOL closed, wakePending;
	NSMutableDictionary *editors, *accessibility;
	NSMutableArray *accessibilityOrder;
	BOOL accessibilityChanged;
	meh_interface dragRouter;
	id dragSource;
	uint64_t cursor;
	BOOL cursorHidden,softwareCursor,pointerInside;
	NSPoint pointerPoint;
	NSImageView *pointerSprite;
	NSImage *dragPreview;
	NSImageView *dragGhost;
	NSSize previewSize;
	NSPoint grabOffset;
	NSTrackingArea *cursorTracking;
	NSString *dropText;
	NSArray *dropFiles;
	uint64_t dropSource;
	NSMutableArray *messages;
	NSDictionary *message;
	NSTimer *timer;
}
- (void)wake:(NSTimer *)sender;
- (void)visibilityChanged:(NSNotification *)note;
- (void)mouseEntered:(NSEvent *)event;
- (void)mouseExited:(NSEvent *)event;
- (void)schedule:(double)delay;
- (void)enqueue:(NSInteger)kind widget:(uint64_t)widget text:(NSString *)text;
- (void)close;
@end
@interface MehGUITextView : NSTextView {
@public
	MehGUIEditor *editor;
	NSUInteger anchor;
	BOOL selecting;
}
@end
@interface MehGUIScrollView : NSScrollView { @public MehGUIEditor *editor; }
@end
@interface MehGUIEditor : NSObject <NSTextViewDelegate> {
@public
	uint64_t handle, widget;
	MehGUIState *gui;
	MehGUITextView *view;
	MehGUIScrollView *proxy;
	NSUndoManager *undo;
	NSString *reported, *compositionOriginal, *placeholder;
	BOOL closed, dirty, queued, submit, multiline, wrap, readonly, enabled, visible, focused;
	NSRect logical, points, clip;
	double factor, density, fontSize, colour[4];
	uint64_t texture;
}
- (void)changed;
- (void)close;
- (char *)configure:(int64_t)units geometry:(meh_list *)geometry font:(double)font colour:(meh_list *)rgba flags:(uint64_t)flags placeholder:(NSString *)text;
- (char *)raster;
@end

static void mehCancelNativeDrag(MehGUIState *gui);
static void mehCloseGUICursor(MehGUIState *gui);
static void mehClearDragGhost(MehGUIState *gui);
static void mehResumeGUICursor(MehGUIState *gui);
static void mehRefreshPointerSprite(MehGUIState *gui);
static MehGUIState *mehGUI(uint64_t h) { return [mehGUIs objectForKey:mehNumber(h)]; }
static MehGUIEditor *mehGUIEditor(uint64_t h) { return [mehGUIEditors objectForKey:mehNumber(h)]; }
static NSView *mehGUIView(MehGUIState *gui) { MehWindowState *s=gui?mehStateForHandle(gui->windowHandle):NULL; return s&&!s->closed?s->canvas:nil; }
API_AVAILABLE(macos(26.0))
static MehCanvasView *mehGUICanvas(MehGUIState *gui) { return (MehCanvasView *)mehGUIView(gui); }
static void mehGUIPost(MehGUIState *gui)
{
	if (!gui || gui->closed || !mehGUIView(gui)) { return; }
	gui->wakePending=YES; NSEvent *event=[(id)objc_getClass("NSEvent") otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0 timestamp:MonotonicTime() windowNumber:0 context:nil subtype:mehGUIWake data1:gui->windowHandle data2:gui->handle];
	[NSApp postEvent:event atStart:NO];
}
@implementation MehGUIState
- (instancetype)init { self=[super init]; if (self) { editors=[mehClassMessage("NSMutableDictionary","alloc") init]; messages=[mehClassMessage("NSMutableArray","alloc") init]; accessibility=[mehClassMessage("NSMutableDictionary","alloc") init]; accessibilityOrder=[mehClassMessage("NSMutableArray","alloc") init]; } return self; }
- (void)wake:(NSTimer *)sender { (void)sender; [timer release]; timer=nil; NSWindow *window=[mehGUIView(self) window]; if ([window isVisible] && ![window isMiniaturized] && ![NSApp isHidden]) { mehGUIPost(self); } }
- (void)schedule:(double)delay
{
	if (closed || !isfinite(delay)) { return; } delay=fmax(0.001,delay);
	NSDate *date=[(id)objc_getClass("NSDate") dateWithTimeIntervalSinceNow:delay];
	if (timer && [[timer fireDate] compare:date]!=NSOrderedDescending) { return; }
	[timer invalidate]; [timer release]; timer=[[(id)objc_getClass("NSTimer") timerWithTimeInterval:delay target:self selector:@selector(wake:) userInfo:nil repeats:NO] retain];
	[mehClassMessage("NSRunLoop","mainRunLoop") addTimer:timer forMode:NSRunLoopCommonModes];
}
- (void)visibilityChanged:(NSNotification *)note
{
	(void)note; if (closed) { return; }; NSWindow *window=[mehGUIView(self) window];
	if (![window isVisible] || [window isMiniaturized] || [NSApp isHidden]) { [timer invalidate]; [timer release]; timer=nil; mehCloseGUICursor(self); mehCancelNativeDrag(self); }
	[self enqueue:5 widget:0 text:@""];
}
- (void)mouseEntered:(NSEvent *)event { pointerInside=YES; pointerPoint=[mehGUIView(self) convertPoint:[event locationInWindow] fromView:nil]; mehResumeGUICursor(self); mehRefreshPointerSprite(self); }
- (void)mouseExited:(NSEvent *)event { (void)event; pointerInside=NO; mehCloseGUICursor(self); [[(id)objc_getClass("NSCursor") arrowCursor] set]; }
- (void)enqueue:(NSInteger)kind widget:(uint64_t)target text:(NSString *)text
{
	if (closed) { return; }
	NSMutableDictionary *entry=mehClassMessage("NSMutableDictionary","dictionary"); [entry setObject:mehNumber(kind) forKey:@"kind"]; [entry setObject:mehNumber(target) forKey:@"widget"]; [entry setObject:text?:@"" forKey:@"text"]; [messages addObject:entry]; mehGUIPost(self);
}
- (void)close
{
	if (closed) { return; } mehCancelNativeDrag(self); mehClearDragGhost(self); mehCloseGUICursor(self); [pointerSprite removeFromSuperview]; [pointerSprite release]; pointerSprite=nil; [mehGUIView(self) removeTrackingArea:cursorTracking]; [cursorTracking release]; cursorTracking=nil; [mehClassMessage("NSNotificationCenter","defaultCenter") removeObserver:self]; [dragPreview release]; dragPreview=nil; dragRouter=(meh_interface){0}; closed=YES; [timer invalidate]; [timer release]; timer=nil;
	NSArray *owned=[[editors allValues] copy]; for (MehGUIEditor *editor in owned) { [editor close]; }; [owned release];
	[editors removeAllObjects]; [messages removeAllObjects]; [accessibility removeAllObjects]; [accessibilityOrder removeAllObjects];
}
- (void)dealloc { [self close]; [editors release]; [messages release]; [accessibility release]; [accessibilityOrder release]; [message release]; [dropText release]; [dropFiles release]; [super dealloc]; }
@end

@implementation MehGUITextView
- (NSString *)accessibilityRole { return editor && !editor->multiline?NSAccessibilityTextFieldRole:NSAccessibilityTextAreaRole; }
- (BOOL)isAccessibilityElement { return editor && !editor->closed && editor->visible && ![editor->proxy isHidden]; }
- (BOOL)becomeFirstResponder
{
	BOOL accepted=[super becomeFirstResponder]; if (accepted && editor && !editor->closed) { editor->focused=YES; [editor->gui enqueue:3 widget:editor->widget text:@"1"]; }; return accepted;
}
- (BOOL)resignFirstResponder
{
	BOOL accepted=[super resignFirstResponder]; if (accepted && editor && !editor->closed) { editor->focused=NO; [editor->gui enqueue:3 widget:editor->widget text:@"0"]; }; return accepted;
}
- (void)drawRect:(NSRect)rect { (void)rect; }
- (void)drawInsertionPointInRect:(NSRect)rect color:(NSColor *)color turnedOn:(BOOL)on { (void)rect; (void)color; (void)on; }
- (NSUndoManager *)undoManager { return editor?editor->undo:[super undoManager]; }
- (void)mouseDown:(NSEvent *)event
{
	if (!editor || !editor->enabled || !editor->visible) { return; }
	[[self window] makeFirstResponder:self];
	NSPoint point=[self convertPoint:[event locationInWindow] fromView:nil]; NSUInteger index=[self characterIndexForInsertionAtPoint:point];
	NSRange range=NSMakeRange(index,0);
	if ([event clickCount]>=3) { range=[[self string] paragraphRangeForRange:range]; }
	else if ([event clickCount]==2) { range=[self selectionRangeForProposedRange:range granularity:NSSelectByWord]; }
	else if ([event modifierFlags]&NSEventModifierFlagShift) { NSRange old=[self selectedRange]; anchor=old.location; range=NSMakeRange(MIN(anchor,index),MAX(anchor,index)-MIN(anchor,index)); }
	else { anchor=index; }
	[self setSelectedRange:range]; selecting=YES; [editor changed];
}
- (void)mouseDragged:(NSEvent *)event
{
	if (!selecting || !editor || !editor->enabled) { return; }
	NSUInteger index=[self characterIndexForInsertionAtPoint:[self convertPoint:[event locationInWindow] fromView:nil]];
	[self setSelectedRange:NSMakeRange(MIN(anchor,index),MAX(anchor,index)-MIN(anchor,index))]; [self scrollRangeToVisible:NSMakeRange(index,0)]; [editor changed];
}
- (void)mouseUp:(NSEvent *)event { (void)event; selecting=NO; if (editor) { [editor changed]; } }
- (void)keyDown:(NSEvent *)event
{
	if ([event keyCode]==48) { return; }
	if ([event keyCode]==36 && editor && editor->multiline && ([event modifierFlags]&NSEventModifierFlagCommand)) { [self unmarkText]; editor->submit=YES; [editor changed]; return; }
	[super keyDown:event];
}
- (void)insertNewline:(id)sender
{
	if (editor && !editor->multiline) { [self unmarkText]; editor->submit=YES; [editor changed]; return; }
	[super insertNewline:sender];
}
- (void)insertText:(id)text replacementRange:(NSRange)range
{
	if (editor && (!editor->enabled || editor->readonly)) { return; }
	if (editor && !editor->multiline) {
		NSString *string=[text isKindOfClass:objc_getClass("NSAttributedString")]?[text string]:text;
		text=[[string componentsSeparatedByCharactersInSet:mehClassMessage("NSCharacterSet","newlineCharacterSet")] componentsJoinedByString:@" "];
	}
	[super insertText:text replacementRange:range]; if (editor && ![self hasMarkedText]) { [editor->compositionOriginal release]; editor->compositionOriginal=nil; }
}
- (void)setMarkedText:(id)text selectedRange:(NSRange)selection replacementRange:(NSRange)replacement
{
	if (editor && (!editor->enabled || editor->readonly)) { return; }
	if (editor && (![self hasMarkedText]) && !editor->compositionOriginal) { editor->compositionOriginal=[[self string] copy]; }
	[super setMarkedText:text selectedRange:selection replacementRange:replacement]; if (editor) { [editor changed]; }
}
- (void)unmarkText { [super unmarkText]; if (editor) { [editor->compositionOriginal release]; editor->compositionOriginal=nil; [editor changed]; } }
@end
@implementation MehGUIScrollView
- (void)scrollWheel:(NSEvent *)event { (void)event; }
- (NSView *)hitTest:(NSPoint)point { (void)point; return nil; }
- (void)reflectScrolledClipView:(NSClipView *)clipView { [super reflectScrolledClipView:clipView]; if (editor) { [editor changed]; } }
@end
@implementation MehGUIEditor
- (instancetype)init
{
	self=[super init]; if (!self) { return nil; }
	dirty=YES; factor=1; density=1; enabled=YES; visible=YES;
	undo=[mehClassMessage("NSUndoManager","alloc") init];
	view=[mehClassMessage("MehGUITextView","alloc") initWithFrame:NSMakeRect(0,0,100,100)]; view->editor=self;
	proxy=[mehClassMessage("MehGUIScrollView","alloc") initWithFrame:NSZeroRect]; proxy->editor=self;
	[view setRichText:NO]; [view setImportsGraphics:NO]; [view setAllowsUndo:YES]; [view setUsesFontPanel:NO]; [view setDrawsBackground:NO]; [view setTextContainerInset:NSMakeSize(0,0)];
	[[view textContainer] setWidthTracksTextView:NO]; [[view textContainer] setHeightTracksTextView:NO];
	[proxy setBorderType:NSNoBorder]; [proxy setDrawsBackground:NO]; [proxy setHasVerticalScroller:NO]; [proxy setHasHorizontalScroller:NO]; [proxy setDocumentView:view];
	[view setDelegate:self]; reported=[@"" copy]; placeholder=[@"" copy]; return self;
}
- (void)textDidChange:(NSNotification *)notification { (void)notification; [self changed]; }
- (void)textViewDidChangeSelection:(NSNotification *)notification { (void)notification; [self changed]; }
- (void)changed { if (closed) { return; }; dirty=YES; if (!queued && gui) { queued=YES; [gui enqueue:1 widget:widget text:@""]; } }
- (char *)configure:(int64_t)units geometry:(meh_list *)geometry font:(double)font colour:(meh_list *)rgba flags:(uint64_t)flags placeholder:(NSString *)text
{
	if (@available(macOS 26.0,*)) {
		MehCanvasView *canvas=mehGUICanvas(gui); if (!canvas || closed) { return "gui: editor is closed"; }
		if (!geometry || geometry->length!=8 || !rgba || rgba->length!=4 || !isfinite(font) || font<=0) { return "gui: invalid editor geometry or font"; }
		double *g=(double *)geometry->items, *c=(double *)rgba->items; for (int i=0;i<8;i++) { if (!isfinite(g[i]) || fabs(g[i])>1e150) { return "gui: invalid editor rectangle"; } }
		if (!mehColour(c) || g[2]<=0 || g[3]<=0) { return "gui: invalid editor appearance"; }
		CGSize pixels=[canvas pixelSize]; MehCanvasLayout layout=[canvas layoutForWidth:pixels.width height:pixels.height]; double backing=[[canvas window] backingScaleFactor];
		double scale=units==1?1:layout.pixelsPerUnit/backing; if (!isfinite(scale) || scale<=0) { return "gui: invalid editor coordinate scale"; }
	NSRect rect=NSMakeRect(g[0]*scale,g[1]*scale,g[2]*scale,g[3]*scale), clipping=NSMakeRect(g[4]*scale,g[5]*scale,g[6]*scale,g[7]*scale);
	if (units==0) { rect.origin.x+=layout.offsetX/backing; rect.origin.y+=layout.offsetY/backing; clipping.origin.x+=layout.offsetX/backing; clipping.origin.y+=layout.offsetY/backing; }
	NSRect oldClip=clip, oldPoints=points;
	BOOL changed=!NSEqualRects(rect,points)||factor!=scale||density!=backing||fontSize!=font*scale||memcmp(colour,c,sizeof(colour))!=0||multiline!=((flags&1)!=0)||wrap!=((flags&2)!=0)||![(placeholder?:@"") isEqualToString:text?:@""];
	logical=NSMakeRect(g[0],g[1],g[2],g[3]); points=rect; clip=NSIntersectionRect(rect,clipping); factor=scale; density=backing; fontSize=font*scale; memcpy(colour,c,sizeof(colour));
	multiline=(flags&1)!=0; wrap=(flags&2)!=0; readonly=(flags&4)!=0; enabled=(flags&8)!=0; visible=(flags&16)!=0;
	[view setEditable:enabled&&!readonly]; [view setSelectable:enabled]; [proxy setHidden:!visible||NSIsEmptyRect(clip)];
	if (changed) {
		[placeholder release]; placeholder=[(text?:@"") copy];
		NSFont *face=[(id)objc_getClass("NSFont") systemFontOfSize:fontSize*mehGUITextScale]; [view setFont:face];
		[view setTextColor:[(id)objc_getClass("NSColor") colorWithSRGBRed:c[0] green:c[1] blue:c[2] alpha:c[3]]];
		[[view textContainer] setContainerSize:NSMakeSize(wrap?rect.size.width*mehGUITextScale:1e9,1e9)]; dirty=YES;
	}
	[[view layoutManager] ensureLayoutForTextContainer:[view textContainer]]; NSRect used=[[view layoutManager] usedRectForTextContainer:[view textContainer]];
	NSSize documentSize=NSMakeSize(fmax(rect.size.width*mehGUITextScale,NSMaxX(used)+mehGUITextScale),fmax(rect.size.height*mehGUITextScale,NSMaxY(used)+mehGUITextScale));
	if (!NSEqualSizes([view frame].size,documentSize)) { [view setFrameSize:documentSize]; }
	NSClipView *viewport=[proxy contentView]; NSPoint origin=[viewport bounds].origin;
	double baseX=(clip.origin.x-points.origin.x)*mehGUITextScale, baseY=(clip.origin.y-points.origin.y)*mehGUITextScale;
	origin.x=fmax(0,origin.x-(oldClip.origin.x-oldPoints.origin.x)*mehGUITextScale)+baseX;
	origin.y=fmax(0,origin.y-(oldClip.origin.y-oldPoints.origin.y)*mehGUITextScale)+baseY;
	if (!NSEqualRects([proxy frame],clip)) { [proxy setFrame:clip]; dirty=YES; }
	NSSize viewportSize=NSMakeSize(clip.size.width*mehGUITextScale,clip.size.height*mehGUITextScale);
	if (!NSEqualSizes([viewport bounds].size,viewportSize)) { [viewport setBoundsSize:viewportSize]; dirty=YES; }
		if (!NSEqualPoints([viewport bounds].origin,origin)) { [viewport scrollToPoint:origin]; dirty=YES; }

		return NULL;
	}
	return "gui: editor is closed";
}
- (char *)raster
{
	if (!dirty && texture) { return NULL; }
	if (@available(macOS 26.0,*)) {
		MehCanvasView *canvas=mehGUICanvas(gui); if (!canvas) { return "gui: canvas is closed"; }
	double w=ceil(points.size.width*density), h=ceil(points.size.height*density); if (w<=0||h<=0||w>16384||h>16384||w*h>16*1024*1024) { return "gui: editor raster exceeds limits"; }
	NSUInteger width=w,height=h,bytes=width*height*4; uint8_t *pixels=calloc(1,bytes); if (!pixels) { return "gui: editor bitmap allocation failed"; }
	CGColorSpaceRef space=CGColorSpaceCreateWithName(kCGColorSpaceSRGB); CGContextRef context=space?CGBitmapContextCreate(pixels,width,height,8,width*4,space,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big):NULL; if (space) { CGColorSpaceRelease(space); }
	if (!context) { free(pixels); return "gui: editor bitmap context failed"; }
	CGContextTranslateCTM(context,0,height); CGContextScaleCTM(context,density/mehGUITextScale,-density/mehGUITextScale);
	NSPoint origin=[[proxy contentView] bounds].origin; origin.x-=(clip.origin.x-points.origin.x)*mehGUITextScale; origin.y-=(clip.origin.y-points.origin.y)*mehGUITextScale;
	CGContextTranslateCTM(context,-origin.x,-origin.y);
	NSGraphicsContext *previous=mehClassMessage("NSGraphicsContext","currentContext"); NSGraphicsContext *graphics=[(id)objc_getClass("NSGraphicsContext") graphicsContextWithCGContext:context flipped:YES]; [(id)objc_getClass("NSGraphicsContext") setCurrentContext:graphics];
	NSLayoutManager *manager=[view layoutManager]; NSTextContainer *container=[view textContainer]; NSRange glyphs=[manager glyphRangeForTextContainer:container];
	NSRange selection=[view selectedRange]; if (selection.length) {
		NSUInteger count=0; NSRect *rects=[manager rectArrayForCharacterRange:selection withinSelectedCharacterRange:selection inTextContainer:container rectCount:&count];
		[[(id)objc_getClass("NSColor") selectedTextBackgroundColor] setFill]; for (NSUInteger i=0;i<count;i++) { NSRectFill(rects[i]); }
	}
	[manager drawBackgroundForGlyphRange:glyphs atPoint:NSZeroPoint]; [manager drawGlyphsForGlyphRange:glyphs atPoint:NSZeroPoint];
	if (![[view string] length] && [placeholder length]) { NSMutableDictionary *attributes=mehClassMessage("NSMutableDictionary","dictionary"); [attributes setObject:[view font] forKey:NSFontAttributeName]; [attributes setObject:[(id)objc_getClass("NSColor") secondaryLabelColor] forKey:NSForegroundColorAttributeName]; NSAttributedString *hint=[[mehClassMessage("NSAttributedString","alloc") initWithString:placeholder attributes:attributes] autorelease]; [hint drawAtPoint:NSZeroPoint]; }
	[(id)objc_getClass("NSGraphicsContext") setCurrentContext:previous]; CGContextRelease(context);
	for (NSUInteger i=0;i<bytes;i+=4) { unsigned alpha=pixels[i+3]; if (alpha) { for (int c=0;c<3;c++) { pixels[i+c]=MIN(255,(pixels[i+c]*255+alpha/2)/alpha); } } }
	meh_list storage={0}; storage.length=bytes; storage.items=(int64_t *)pixels; uint64_t next=0; char *failure=[canvas upload:&storage width:width height:height result:&next]; free(pixels);
		if (failure) { return failure; }; [canvas closeTexture:texture]; texture=next; dirty=NO; return NULL;
	}
	return "gui: canvas is closed";
}
- (void)close
{
	if (closed) { return; }; closed=YES; view->editor=nil; proxy->editor=nil; [view setAccessibilityParent:nil]; [view setDelegate:nil];
	if ([[view window] firstResponder]==view) { [[view window] makeFirstResponder:mehGUIView(gui)]; }
	[[view inputContext] discardMarkedText]; [proxy removeFromSuperview]; if (@available(macOS 26.0,*)) { [mehGUICanvas(gui) closeTexture:texture]; }; texture=0;
	[mehGUIEditors removeObjectForKey:mehNumber(handle)];
}
- (void)dealloc { [self close]; [view release]; [proxy release]; [undo release]; [reported release]; [compositionOriginal release]; [placeholder release]; [super dealloc]; }
@end

uint64_t guiNativeOpen(uint64_t canvas)
{
	@autoreleasepool {
		MehWindowState *window=mehStateForHandle(canvas);
		if (![(id)objc_getClass("NSThread") isMainThread] || !window || window->closed || !window->canvas) { mehGUIError="gui: an open canvas on the UI thread is required"; return 0; }
		if (!mehGUIs) { mehGUIs=[mehClassMessage("NSMutableDictionary","alloc") init]; mehGUIEditors=[mehClassMessage("NSMutableDictionary","alloc") init]; }
		MehGUIState *state=[[mehClassMessage("MehGUIState","alloc") init] autorelease]; state->handle=mehNextGUIHandle++; state->windowHandle=canvas;
		state->cursorTracking=[mehClassMessage("NSTrackingArea","alloc") initWithRect:NSZeroRect options:NSTrackingMouseEnteredAndExited|NSTrackingActiveAlways|NSTrackingInVisibleRect owner:state userInfo:nil]; [mehGUIView(state) addTrackingArea:state->cursorTracking];
		for (NSString *name in [(id)objc_getClass("NSArray") arrayWithObjects:NSWindowDidMiniaturizeNotification,NSWindowDidDeminiaturizeNotification,NSWindowDidChangeOcclusionStateNotification,NSApplicationDidHideNotification,NSApplicationDidUnhideNotification,nil]) { [mehClassMessage("NSNotificationCenter","defaultCenter") addObserver:state selector:@selector(visibilityChanged:) name:name object:nil]; }
		[mehGUIs setObject:state forKey:mehNumber(state->handle)]; return state->handle;
	}
}
char *guiNativeError(void) { return (char *)mehGUIError; }
void guiNativeClose(uint64_t h) { @autoreleasepool { MehGUIState *state=[[mehGUI(h) retain] autorelease]; [state close]; [mehGUIs removeObjectForKey:mehNumber(h)]; } }
void guiNativeWake(uint64_t h,double delay) { @autoreleasepool { [mehGUI(h) schedule:delay]; } }
int64_t guiNativeNext(uint64_t h)
{
	@autoreleasepool { MehGUIState *state=mehGUI(h); if (!state || state->closed || ![state->messages count]) { return 0; }; [state->message release]; state->message=[[state->messages objectAtIndex:0] retain]; [state->messages removeObjectAtIndex:0]; return [[state->message objectForKey:@"kind"] longLongValue]; }
}
uint64_t guiNativeWidget(uint64_t h) { MehGUIState *state=mehGUI(h); return [[state->message objectForKey:@"widget"] unsignedLongLongValue]; }
char *guiNativeText(uint64_t h) { MehGUIState *state=mehGUI(h); return (char *)[[state->message objectForKey:@"text"] UTF8String]; }
uint64_t guiEditorOpen(uint64_t guiHandle,uint64_t widget,char *text)
{
	@autoreleasepool { MehGUIState *gui=mehGUI(guiHandle); NSView *canvas=mehGUIView(gui); if (!canvas || gui->closed) { mehGUIError="gui: editor requires an open GUI"; return 0; }; MehGUIEditor *editor=[[mehClassMessage("MehGUIEditor","alloc") init] autorelease]; editor->gui=gui; editor->handle=mehNextEditorHandle++; editor->widget=widget; [gui->editors setObject:editor forKey:mehNumber(editor->handle)]; [mehGUIEditors setObject:editor forKey:mehNumber(editor->handle)]; [canvas addSubview:editor->proxy]; [editor->view setString:mehString(text)?:@""]; [editor->reported release]; editor->reported=[[editor->view string] copy]; return editor->handle; }
}
void guiEditorClose(uint64_t h) { @autoreleasepool { MehGUIEditor *editor=[[mehGUIEditor(h) retain] autorelease]; if (!editor) { return; }; [editor close]; [editor->gui->editors removeObjectForKey:mehNumber(h)]; } }
char *guiEditorConfigure(uint64_t h,int64_t units,meh_list *geometry,double font,meh_list *colour,uint64_t flags,char *placeholder)
{ @autoreleasepool { MehGUIEditor *editor=mehGUIEditor(h); return editor?[editor configure:units geometry:geometry font:font colour:colour flags:flags placeholder:mehString(placeholder)]:"gui: editor is closed"; } }
char *guiEditorSetText(uint64_t h,char *text)
{ @autoreleasepool { MehGUIEditor *editor=mehGUIEditor(h); NSString *value=mehString(text); if (!editor || !value) { return "gui: editor is closed or text is invalid"; }; [[editor->view inputContext] discardMarkedText]; [editor->view unmarkText]; [editor->view setString:value]; [editor->undo removeAllActions]; [editor->reported release]; editor->reported=[value copy]; editor->submit=NO; [editor changed]; return NULL; } }
char *guiEditorText(uint64_t h) { MehGUIEditor *editor=mehGUIEditor(h); return editor?(char *)[[editor->view string] UTF8String]:""; }
uint64_t guiEditorFlags(uint64_t h)
{
	@autoreleasepool { MehGUIEditor *editor=mehGUIEditor(h); if (!editor) { return 0; }; uint64_t flags=editor->submit?2:0; editor->submit=NO; editor->queued=NO; if (![editor->view hasMarkedText] && ![editor->reported isEqualToString:[editor->view string]]) { flags|=1; [editor->reported release]; editor->reported=[[editor->view string] copy]; }; return flags; }
}
void guiEditorFocus(uint64_t h,bool focus)
{
	@autoreleasepool { MehGUIEditor *editor=mehGUIEditor(h); if (!editor) { return; }; editor->focused=focus; NSWindow *window=[editor->view window]; if (focus) { [window makeFirstResponder:editor->view]; [editor->view scrollRangeToVisible:[editor->view selectedRange]]; [editor->gui schedule:.5]; } else if ([window firstResponder]==editor->view) { [editor->view unmarkText]; [window makeFirstResponder:mehGUIView(editor->gui)]; }; [editor changed]; }
}
void guiEditorCancel(uint64_t h)
{
	@autoreleasepool { MehGUIEditor *editor=mehGUIEditor(h); if (!editor) { return; }; NSString *original=[editor->compositionOriginal copy]; [[editor->view inputContext] discardMarkedText]; [editor->view unmarkText]; if (original) { [editor->view setString:original]; [original release]; }; editor->view->selecting=NO; [editor changed]; }
}
void guiEditorReset(uint64_t h)
{ @autoreleasepool { MehGUIEditor *editor=mehGUIEditor(h); if (!editor) { return; }; guiEditorCancel(h); [editor->undo removeAllActions]; [editor->view setSelectedRange:NSMakeRange(0,0)]; editor->submit=NO; [editor->reported release]; editor->reported=[[editor->view string] copy]; } }
char *guiEditorDraw(uint64_t h)
{ @autoreleasepool { MehGUIEditor *editor=mehGUIEditor(h); if (!editor) { return "gui: editor is closed"; }; char *e=[editor raster]; if (e) { return e; }; double values[]={editor->logical.origin.x,editor->logical.origin.y,editor->logical.size.width,editor->logical.size.height,0,0,0}; if (@available(macOS 26.0,*)) { return [mehGUICanvas(editor->gui) image:editor->texture values:values]; }; return "gui: canvas is closed"; } }
double guiEditorCaret(uint64_t h,int64_t index)
{
	@autoreleasepool { MehGUIEditor *editor=mehGUIEditor(h); if (!editor || index<0 || index>4) { return 0; }; if (index==4) { return editor->focused&&[editor->view selectedRange].length==0&&fmod(MonotonicTime(),1.0)<.5; }; NSRect screen=[editor->view firstRectForCharacterRange:NSMakeRange([editor->view selectedRange].location,0) actualRange:NULL]; NSRect window=[[editor->view window] convertRectFromScreen:screen]; NSRect rect=[mehGUIView(editor->gui) convertRect:window fromView:nil]; double values[]={(rect.origin.x-editor->points.origin.x)/editor->factor,(rect.origin.y-editor->points.origin.y)/editor->factor,fmax(1/editor->density,rect.size.width)/editor->factor,rect.size.height/editor->factor}; return values[index]; }
}
static NSUInteger mehGUIBoundary(NSString *text,int64_t count,BOOL *valid)
{
	NSUInteger offset=0; if (count<0) { *valid=NO; return 0; }; for (int64_t i=0;i<count;i++) { if (offset>=[text length]) { *valid=NO; return 0; }; offset=NSMaxRange([text rangeOfComposedCharacterSequenceAtIndex:offset]); }; *valid=YES; return offset;
}
char *guiEditorSelect(uint64_t h,int64_t start,int64_t length)
{
	@autoreleasepool { MehGUIEditor *editor=mehGUIEditor(h); if (!editor || start<0 || length<0 || start>INT64_MAX-length) { return "gui: invalid editor selection"; }; NSString *text=[editor->view string]; BOOL a=NO,b=NO; NSUInteger first=mehGUIBoundary(text,start,&a),last=mehGUIBoundary(text,start+length,&b); if (!a||!b) { return "gui: selection outside text"; }; [editor->view setSelectedRange:NSMakeRange(first,last-first)]; [editor changed]; return NULL; }
}
int64_t guiEditorSelection(uint64_t h,int64_t index)
{
	MehGUIEditor *editor=mehGUIEditor(h); if (!editor) { return 0; }; NSRange range=[editor->view selectedRange]; NSString *text=[editor->view string]; NSUInteger end=index==0?range.location:NSMaxRange(range),offset=0; int64_t count=0; while (offset<end && offset<[text length]) { offset=NSMaxRange([text rangeOfComposedCharacterSequenceAtIndex:offset]); count++; }; return count;
}
bool guiEditorCommand(uint64_t h,int64_t command)
{
	@autoreleasepool { MehGUIEditor *editor=mehGUIEditor(h); if (!editor || !editor->enabled) { return false; }; if (command==1) { [editor->view selectAll:nil]; } else if (command==2) { [editor->view copy:nil]; } else if (command==3 && !editor->readonly) { [editor->view cut:nil]; } else if (command==4 && !editor->readonly) { [editor->view paste:nil]; } else if (command==5 && !editor->readonly && [editor->undo canUndo]) { [editor->undo undo]; } else if (command==6 && !editor->readonly && [editor->undo canRedo]) { [editor->undo redo]; } else { return false; }; [editor changed]; return true; }
}
bool guiEditorScroll(uint64_t h,double x,double y)
{
	@autoreleasepool { MehGUIEditor *editor=mehGUIEditor(h); if (!editor || !isfinite(x)||!isfinite(y)) { return false; }; NSClipView *clip=[editor->proxy contentView]; NSPoint before=[clip bounds].origin; NSPoint point=NSMakePoint(fmax(0,before.x-x*mehGUITextScale),fmax(0,before.y-y*mehGUITextScale)); [clip scrollToPoint:point]; [editor->proxy reflectScrolledClipView:clip]; return !NSEqualPoints(before,[clip bounds].origin); }
}

static void mehCloseGUIs(uint64_t windowHandle)
{
	NSArray *owned=[[mehGUIs allValues] copy]; for (MehGUIState *state in owned) { if (state->windowHandle==windowHandle) { guiNativeClose(state->handle); } }; [owned release];
}

bool guiEditorPointer(uint64_t h,int64_t kind,double x,double y,int64_t clicks,uint64_t modifiers)
{
	@autoreleasepool {
		MehGUIEditor *editor=mehGUIEditor(h); if (!editor || !editor->enabled || !editor->visible || !isfinite(x) || !isfinite(y)) { return false; }
		MehGUITextView *view=editor->view;
		if (kind==3) { BOOL selecting=view->selecting; view->selecting=NO; return selecting; }
		if (kind!=2 && (kind!=1 || !view->selecting)) { return false; }
		NSPoint origin=[[editor->proxy contentView] bounds].origin;
		origin.x-=(editor->clip.origin.x-editor->points.origin.x)*mehGUITextScale;
		origin.y-=(editor->clip.origin.y-editor->points.origin.y)*mehGUITextScale;
		NSPoint point=NSMakePoint((x-editor->logical.origin.x)*editor->factor*mehGUITextScale+origin.x,(y-editor->logical.origin.y)*editor->factor*mehGUITextScale+origin.y);
		NSUInteger index=[view characterIndexForInsertionAtPoint:point]; NSRange range=NSMakeRange(index,0);
		if (kind==2) {
			if (clicks>=3) { range=[[view string] paragraphRangeForRange:range]; view->anchor=range.location; }
			else if (clicks==2) { range=[view selectionRangeForProposedRange:range granularity:NSSelectByWord]; view->anchor=range.location; }
			else if (modifiers&NSEventModifierFlagShift) { view->anchor=[view selectedRange].location; range=NSMakeRange(MIN(view->anchor,index),MAX(view->anchor,index)-MIN(view->anchor,index)); }
			else { view->anchor=index; }
			view->selecting=YES;
		} else { range=NSMakeRange(MIN(view->anchor,index),MAX(view->anchor,index)-MIN(view->anchor,index)); }
		[view setSelectedRange:range]; [view scrollRangeToVisible:NSMakeRange(index,0)]; [editor changed]; return true;
	}
}

void guiEditorHide(uint64_t h) { MehGUIEditor *editor=mehGUIEditor(h); if (editor) { [editor->proxy setHidden:YES]; } }

#include "accessibility.m"

bool guiEditorAlive(uint64_t h) { return mehGUIEditor(h)!=nil; }

static uint64_t mehTakeGUIWake(uint64_t windowHandle)
{
	for (MehGUIState *gui in [mehGUIs allValues]) { if (!gui->closed && gui->windowHandle==windowHandle && gui->wakePending) { gui->wakePending=NO; return gui->handle; } }; return 0;
}

#include "native_cursor.m"
#include "native_drag.m"

bool guiNativeVisible(uint64_t h) { NSWindow *window=[mehGUIView(mehGUI(h)) window]; return window && [window isVisible] && ![window isMiniaturized] && ![NSApp isHidden]; }
