#import <AppKit/AppKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <stdint.h>
#include <stdlib.h>
#import <QuartzCore/CADisplayLink.h>
#import <QuartzCore/CABase.h>
#include <math.h>
// Meh emits image.Point/Rect into the bridge; avoid legacy MacTypes names.
#define Point MehImagePoint
#define Rect MehImageRect
#include "meh_bridge.h"
#undef Point
#undef Rect
#include "canvas.h"

typedef struct MehWindowState MehWindowState;

@interface MehWindowDelegate : NSObject <NSWindowDelegate, NSApplicationDelegate>
- (instancetype)initWithState:(MehWindowState *)state;
- (void)requestQuit:(id)sender;
- (void)frame:(CADisplayLink *)link;
- (void)visibilityChanged:(NSNotification *)notification;
- (void)sleepChanged:(NSNotification *)notification;
- (void)menuCommand:(NSMenuItem *)sender;
@end

// NSWindow is an implementation detail; the application owns this sole slot.
struct MehWindowState {
	NSWindow *window;
	NSEvent *pointerEvent;
	NSMutableIndexSet *pointerButtons;
	uint64_t resizeGeneration;
	MehWindowDelegate *delegate;
	NSMenu *mainMenu;
	NSMenu *previousMenu;
	NSMenu *previousServices;
	id previousDelegate;
	NSMutableDictionary *menus;
	NSMutableSet *commandIDs;
	NSMutableArray *commands, *notifications;
	uint64_t handle;
	BOOL closed;
	BOOL quitRequested;
	BOOL cleaning;
	NSView *canvas;
	CADisplayLink *displayLink;
	BOOL suspended, sleeping, pendingFrame, wakeQueued, preferInput, hasBaseline;
	double timestamp, targetTimestamp, deliveredTimestamp;
	NSInteger frameGeneration;
	BOOL mouseCaptured, fullscreenChanging, fullscreenTarget;
	CGPoint mouseRestore;
	double captureSince;
};

static MehWindowState *mehWindowState;
static uint64_t mehNextHandle = 1;
static void mehCloseGUIs(uint64_t handle);
static void mehNotifyViewport(NSView *canvas);
static uint64_t mehTakeGUIWake(uint64_t windowHandle);
static const int64_t mehQuitRequest = 8;

static id mehClassMessage(const char *className, const char *selectorName);

static const short mehFrameWake = 23117;
static NSInteger mehFrameGeneration;

double MonotonicTime(void) { return CACurrentMediaTime(); }

static void mehResetFrames(MehWindowState *state)
{
	state->pendingFrame = NO;
	// AppKit may consume a queued wake during fullscreen/Space transitions.
	// The next display callback must be able to post a fresh one on resume.
	state->wakeQueued = NO;
	state->hasBaseline = NO;
	state->timestamp = state->targetTimestamp = state->deliveredTimestamp = 0;
}

static void mehRefreshFrames(MehWindowState *state)
{
	if (!state || !state->displayLink) { return; }
	CGSize size = [(CAMetalLayer *)[state->canvas layer] drawableSize];
	NSSize bounds = [state->canvas bounds].size;
	BOOL suspended = state->sleeping || state->closed || ![state->window isVisible] ||
		[state->window isMiniaturized] || [NSApp isHidden] || size.width <= 0 || size.height <= 0 || bounds.width <= 0 || bounds.height <= 0;
	if (suspended != state->suspended) { mehResetFrames(state); }
	state->suspended = suspended;
	[state->displayLink setPaused:suspended];
}

static void mehRecordFrame(MehWindowState *state, double timestamp, double target)
{
	mehRefreshFrames(state);
	if (!state || !state->displayLink || state->suspended || !isfinite(timestamp) ||
		!isfinite(target) || (state->hasBaseline && timestamp < state->deliveredTimestamp)) { return; }
	state->timestamp = timestamp;
	state->targetTimestamp = target;
	state->pendingFrame = YES;
	if (!state->wakeQueued) {
		state->wakeQueued = YES;
		NSEvent *wake = [(id)objc_getClass("NSEvent") otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint
			modifierFlags:0 timestamp:MonotonicTime() windowNumber:0 context:nil
			subtype:mehFrameWake data1:state->frameGeneration data2:0];
		[NSApp postEvent:wake atStart:NO];
	}
}

static Event mehTakeFrame(MehWindowState *state)
{
	Event event = {0};
	event.Kind = 9;
	event.Timestamp = state->timestamp;
	event.TargetTimestamp = state->targetTimestamp;
	event.Delta = state->hasBaseline ? state->timestamp - state->deliveredTimestamp : 0;
	state->deliveredTimestamp = state->timestamp;
	state->hasBaseline = YES;
	state->pendingFrame = NO;
	state->preferInput = YES;
	return event;
}

// Use ordinary runtime messages for compatibility with Meh's native linker.
static id mehClassMessage(const char *className, const char *selectorName)
{
	return ((id (*)(id, SEL))objc_msgSend)((id)objc_getClass(className), sel_registerName(selectorName));
}

static NSString *mehString(const char *text)
{
	return text == NULL ? nil : [[mehClassMessage("NSString", "alloc") initWithUTF8String:text] autorelease];
}

static NSNumber *mehNumber(uint64_t value)
{
	return [[mehClassMessage("NSNumber", "alloc") initWithUnsignedLongLong:value] autorelease];
}

static MehWindowState *mehStateForHandle(uint64_t handle)
{
	return handle != 0 && mehWindowState != NULL && mehWindowState->handle == handle
		? mehWindowState : NULL;
}

#include "pointer.m"

static void mehRequestQuit(MehWindowState *state)
{
	if (state != NULL && !state->closed && !state->cleaning) {
		state->quitRequested = YES;
	}
}

static void mehPostWindowEvent(MehWindowState *state, int64_t kind, uint64_t code)
{
	if (!state || state->closed) { return; }
	[state->notifications addObject:mehNumber(kind|(code<<8))];
	NSEvent *event=[(id)objc_getClass("NSEvent") otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0 timestamp:MonotonicTime() windowNumber:0 context:nil subtype:23119 data1:state->handle data2:kind|(code<<8)];
	[NSApp postEvent:event atStart:NO];
}
static void mehNotifyViewport(NSView *canvas) { if (mehWindowState && mehWindowState->canvas==canvas) { mehPostWindowEvent(mehWindowState,12,0); } }
@implementation MehWindowDelegate {

	MehWindowState *_state;
}

- (instancetype)initWithState:(MehWindowState *)state
{
	self = [super init];
	if (self != nil) { _state = state; }
	return self;
}

- (void)frame:(CADisplayLink *)link
{
	mehRecordFrame(_state, [link timestamp], [link targetTimestamp]);
}
- (void)visibilityChanged:(NSNotification *)notification
{
	(void)notification;
	if (![_state->window isVisible] || [_state->window isMiniaturized] || [NSApp isHidden]) { mehReleaseMouse(_state); }
	mehRefreshFrames(_state);
}
- (void)sleepChanged:(NSNotification *)notification
{
	_state->sleeping = [[notification name] isEqualToString:NSWorkspaceWillSleepNotification];
	if (_state->sleeping) { mehReleaseMouse(_state); }
	mehResetFrames(_state);
	mehRefreshFrames(_state);
}

- (void)windowDidBecomeKey:(NSNotification *)notification { (void)notification; mehPostWindowEvent(_state,13,1); }
- (void)applicationDidBecomeActive:(NSNotification *)notification
{
	(void)notification;
	mehResetFrames(_state); mehRefreshFrames(_state);
	// A fullscreen window can remain key across Command-Tab, so window-key
	// notifications alone do not reliably restore the game's active state.
	mehPostWindowEvent(_state,13,1);
}
- (void)applicationDidResignActive:(NSNotification *)notification
{
	(void)notification;
	mehReleaseMouse(_state); mehResetFrames(_state); mehRefreshFrames(_state);
	mehPostWindowEvent(_state,13,0);
}
- (void)windowWillStartLiveResize:(NSNotification *)notification
{
	(void)notification;
	_state->resizeGeneration++;
}
- (void)windowDidResignKey:(NSNotification *)notification { (void)notification; mehReleaseMouse(_state); mehPostWindowEvent(_state,13,0); }
- (void)windowWillEnterFullScreen:(NSNotification *)notification { (void)notification; mehReleaseMouse(_state); _state->fullscreenChanging=YES; _state->fullscreenTarget=YES; }
- (void)windowWillExitFullScreen:(NSNotification *)notification { (void)notification; mehReleaseMouse(_state); _state->fullscreenChanging=YES; _state->fullscreenTarget=NO; }
- (void)windowDidEnterFullScreen:(NSNotification *)notification { (void)notification; _state->fullscreenChanging=NO; mehPostWindowEvent(_state,12,0); }
- (void)windowDidExitFullScreen:(NSNotification *)notification { (void)notification; _state->fullscreenChanging=NO; mehPostWindowEvent(_state,12,0); }
- (void)windowDidFailToEnterFullScreen:(NSWindow *)window { (void)window; _state->fullscreenChanging=NO; mehPostWindowEvent(_state,12,0); }
- (void)windowDidFailToExitFullScreen:(NSWindow *)window { (void)window; _state->fullscreenChanging=NO; mehPostWindowEvent(_state,12,0); }
- (BOOL)windowShouldClose:
(NSWindow *)sender
{
	(void)sender;
	mehRequestQuit(_state);
	return NO;
}

- (void)windowWillClose:(NSNotification *)notification
{
	(void)notification;
	mehReleaseMouse(_state);
	_state->closed = YES;
}

- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)sender
{
	(void)sender;
	mehRequestQuit(_state);
	return NSTerminateCancel;
}

- (void)requestQuit:(id)sender
{
	(void)sender;
	mehRequestQuit(_state);
}

- (void)menuCommand:(NSMenuItem *)sender
{
	if (!_state->closed) {
		[_state->commands addObject:[sender representedObject]];
	}
}
@end

static BOOL mehValidTitle(NSString *title)
{
	return title != nil && [[title stringByTrimmingCharactersInSet:
		mehClassMessage("NSCharacterSet", "whitespaceAndNewlineCharacterSet")] length] != 0;
}

static NSMenuItem *mehAddNativeItem(NSMenu *menu, NSString *title, SEL action,
	NSString *key, NSUInteger modifiers, id target)
{
	NSMenuItem *item = [mehClassMessage("NSMenuItem", "alloc") initWithTitle:title action:action keyEquivalent:key];
	[item setKeyEquivalentModifierMask:modifiers];
	[item setTarget:target];
	[menu addItem:item];
	[item release];
	return item;
}

static NSMenu *mehAddNativeMenu(NSMenu *parent, NSString *title)
{
	NSMenuItem *item = mehAddNativeItem(parent, title, NULL, @"", 0, nil);
	NSMenu *menu = [mehClassMessage("NSMenu", "alloc") initWithTitle:title];
	[item setSubmenu:menu];
	[menu release];
	return menu;
}

static void mehInstallMenus(MehWindowState *state, NSString *name)
{
	NSApplication *app = mehClassMessage("NSApplication", "sharedApplication");
	state->previousMenu = [[app mainMenu] retain];
	state->previousServices = [[app servicesMenu] retain];
	state->previousDelegate = [[app delegate] retain];
	state->mainMenu = [mehClassMessage("NSMenu", "alloc") initWithTitle:@""];
	NSMenu *menu = mehAddNativeMenu(state->mainMenu, name);
	mehAddNativeItem(menu, [@"About " stringByAppendingString:name],
		@selector(orderFrontStandardAboutPanel:), @"", 0, app);
	[menu addItem:mehClassMessage("NSMenuItem", "separatorItem")];
	NSMenu *services = mehAddNativeMenu(menu, @"Services");
	[app setServicesMenu:services];
	[menu addItem:mehClassMessage("NSMenuItem", "separatorItem")];
	mehAddNativeItem(menu, [@"Hide " stringByAppendingString:name], @selector(hide:),
		@"h", NSEventModifierFlagCommand, app);
	mehAddNativeItem(menu, @"Hide Others", @selector(hideOtherApplications:),
		@"h", NSEventModifierFlagCommand | NSEventModifierFlagOption, app);
	mehAddNativeItem(menu, @"Show All", @selector(unhideAllApplications:), @"", 0, app);
	[menu addItem:mehClassMessage("NSMenuItem", "separatorItem")];
	mehAddNativeItem(menu, [@"Quit " stringByAppendingString:name], @selector(requestQuit:),
		@"q", NSEventModifierFlagCommand, state->delegate);
	NSMenu *view = mehAddNativeMenu(state->mainMenu, @"View");
	mehAddNativeItem(view, @"Enter Full Screen", @selector(toggleFullScreen:),
		@"f", NSEventModifierFlagCommand | NSEventModifierFlagControl, nil);
	NSMenu *window = mehAddNativeMenu(state->mainMenu, @"Window");
	mehAddNativeItem(window, @"Minimise", @selector(performMiniaturize:),
		@"m", NSEventModifierFlagCommand, nil);
	[app setDelegate:state->delegate];
	[app setMainMenu:state->mainMenu];
}

void windowOpen(char *name, int64_t width, int64_t height, bool focus, meh_ret_windowOpen *out)
{
	@autoreleasepool {
		out->f0 = 0;
		out->f1 = NULL;
		if (!((BOOL (*)(id, SEL))objc_msgSend)((id)objc_getClass("NSThread"), sel_registerName("isMainThread"))) {
			out->f1 = "application must be created on the UI thread";
			return;
		}
		if (mehWindowState != NULL) {
			out->f1 = "only one live application and main window is supported";
			return;
		}
		NSString *title = name == NULL ? nil : mehString(name);
		if (!mehValidTitle(title) || width <= 0 || height <= 0) {
			out->f1 = "application name and positive window dimensions are required";
			return;
		}
		NSApplication *app = mehClassMessage("NSApplication", "sharedApplication");
		if (app == nil || ([app activationPolicy] != NSApplicationActivationPolicyRegular &&
			![app setActivationPolicy:NSApplicationActivationPolicyRegular])) {
			out->f1 = "could not initialise Cocoa application";
			return;
		}
		MehWindowState *state = calloc(1, sizeof(*state));
		if (state == NULL) {
			out->f1 = "could not allocate application state";
			return;
		}
		state->window = [mehClassMessage("NSWindow", "alloc") initWithContentRect:NSMakeRect(0, 0, width, height)
			styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskResizable | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable
			backing:NSBackingStoreBuffered defer:NO];
		[state->window setAcceptsMouseMovedEvents:YES];
		state->delegate = [mehClassMessage("MehWindowDelegate", "alloc") initWithState:state];
		state->pointerButtons = [mehClassMessage("NSMutableIndexSet", "alloc") init];
		state->menus = [mehClassMessage("NSMutableDictionary", "alloc") init];
		state->commandIDs = [mehClassMessage("NSMutableSet", "alloc") init];
		state->commands = [mehClassMessage("NSMutableArray", "alloc") init]; state->notifications=[mehClassMessage("NSMutableArray","alloc") init];
		if (state->window == nil || state->delegate == nil || state->pointerButtons == nil || state->menus == nil ||
			state->commandIDs == nil || state->commands == nil) {
			[state->window release]; [state->pointerEvent release];
			[state->pointerButtons release];
			[state->delegate release];
			[state->menus release];
			[state->commandIDs release];
			[state->commands release]; [state->notifications release];
			free(state);
			out->f1 = "could not create Cocoa window state";
			return;
		}
		state->handle = mehNextHandle++;
		if (state->handle == 0) { state->handle = mehNextHandle++; }
		mehWindowState = state;
		NSNotificationCenter *center = mehClassMessage("NSNotificationCenter", "defaultCenter");
		NSString *windowNotifications[] = {NSWindowDidMiniaturizeNotification, NSWindowDidDeminiaturizeNotification, NSWindowDidResizeNotification, NSWindowDidChangeOcclusionStateNotification};
		for (NSUInteger i = 0; i < 4; ++i) {
			NSString *name = windowNotifications[i];
			[center addObserver:state->delegate selector:@selector(visibilityChanged:) name:name object:state->window];
		}
		NSString *applicationNotifications[] = {NSApplicationDidHideNotification, NSApplicationDidUnhideNotification};
		for (NSUInteger i = 0; i < 2; ++i) {
			NSString *name = applicationNotifications[i];
			[center addObserver:state->delegate selector:@selector(visibilityChanged:) name:name object:app];
		}
		NSNotificationCenter *workspaceCenter = [mehClassMessage("NSWorkspace", "sharedWorkspace") notificationCenter];
		NSString *sleepNames[] = {NSWorkspaceWillSleepNotification, NSWorkspaceDidWakeNotification};
		for (NSUInteger i = 0; i < 2; ++i) {
			NSString *name = sleepNames[i];
			[workspaceCenter addObserver:state->delegate selector:@selector(sleepChanged:) name:name object:nil];
		}
		[state->window setReleasedWhenClosed:NO];

		[state->window setTitle:title];
		[state->window setDelegate:state->delegate];
		[state->window setCollectionBehavior:NSWindowCollectionBehaviorFullScreenPrimary];
		[state->window center];
		mehInstallMenus(state, title);
		[app finishLaunching];
		if (focus) {
			[state->window makeKeyAndOrderFront:nil];
			[app activateIgnoringOtherApps:YES];
		} else {
			[state->window orderFront:nil];
		}
		out->f0 = state->handle;
	}
}

static BOOL mehShortcutExists(NSMenu *menu, NSString *key, NSUInteger modifiers)
{
	for (NSMenuItem *item in [menu itemArray]) {
		if ([[item keyEquivalent] isEqualToString:key] &&
			[item keyEquivalentModifierMask] == modifiers) { return YES; }
		if ([item submenu] != nil && mehShortcutExists([item submenu], key, modifiers)) { return YES; }
	}
	return NO;
}

void windowAddMenu(uint64_t handle, uint64_t parent, char *title, meh_ret_windowAddMenu *out)
{
	@autoreleasepool {
		out->f0 = 0;
		out->f1 = NULL;
		MehWindowState *state = mehStateForHandle(handle);
		NSMenu *menu = state == NULL ? nil : parent == 0 ? state->mainMenu :
			[state->menus objectForKey:mehNumber(parent)];
		NSString *name = title == NULL ? nil : mehString(title);
		if (state == NULL || state->closed || menu == nil || !mehValidTitle(name)) {
			out->f1 = "invalid application, menu handle or menu title";
			return;
		}
		for (NSMenuItem *item in [menu itemArray]) {
			if ([[item title] isEqualToString:name]) {
				out->f1 = "menu title is already in use";
				return;
			}
		}
		uint64_t id = mehNextHandle++;
		if (id == 0) { id = mehNextHandle++; }
		[state->menus setObject:mehAddNativeMenu(menu, name) forKey:mehNumber(id)];
		out->f0 = id;
	}
}

char *windowAddItem(uint64_t handle, uint64_t menuID, uint64_t id,
	char *title, char *key, uint64_t modifiers)
{
	@autoreleasepool {
		MehWindowState *state = mehStateForHandle(handle);
		NSMenu *menu = [(state == NULL ? nil : state->menus) objectForKey:mehNumber(menuID)];
		NSString *name = title == NULL ? nil : mehString(title);
		NSString *equivalent = key == NULL ? nil : mehString(key);
		NSUInteger allowed = NSEventModifierFlagCommand | NSEventModifierFlagOption |
			NSEventModifierFlagControl | NSEventModifierFlagShift;
		if (state == NULL || state->closed || menu == nil || !mehValidTitle(name)) {
			return "invalid application, menu handle or item title";
		}
		if (id == 0 || [state->commandIDs containsObject:mehNumber(id)]) {
			return "command ID must be nonzero and unique within the application";
		}
		if (equivalent == nil || (modifiers & ~allowed) != 0 ||
			([equivalent length] == 0 && modifiers != 0) ||
			[equivalent lengthOfBytesUsingEncoding:NSUTF32LittleEndianStringEncoding] > 4) {
			return "shortcut must be empty or one Unicode character with supported modifiers";
		}
		// Canonicalise uppercase equivalents to lower case plus Shift for conflict checks.
		NSString *lower = [equivalent lowercaseString];
		if ([lower lengthOfBytesUsingEncoding:NSUTF32LittleEndianStringEncoding] > 4) {
			return "shortcut must have a single-character lowercase equivalent";
		}
		if (![equivalent isEqualToString:lower]) { modifiers |= NSEventModifierFlagShift; }
		equivalent = lower;
		if ([equivalent length] != 0 && mehShortcutExists(state->mainMenu, equivalent, modifiers)) {
			return "shortcut is already assigned to a menu item";
		}
		NSMenuItem *item = mehAddNativeItem(menu, name, @selector(menuCommand:),
			equivalent, modifiers, state->delegate);
		[item setRepresentedObject:mehNumber(id)];
		[state->commandIDs addObject:mehNumber(id)];
		return NULL;
	}
}

char *windowAddSeparator(uint64_t handle, uint64_t menuID)
{
	@autoreleasepool {
		MehWindowState *state = mehStateForHandle(handle);
		NSMenu *menu = [(state == NULL ? nil : state->menus) objectForKey:mehNumber(menuID)];
		if (state == NULL || state->closed || menu == nil) { return "invalid application or menu handle"; }
		[menu addItem:mehClassMessage("NSMenuItem", "separatorItem")];
		return NULL;
	}
}

char *windowStartFrames(uint64_t handle)
{
	MehWindowState *state = mehStateForHandle(handle);
	if (!state || state->closed || !state->canvas) { return "frames: an open canvas is required"; }
	if (state->displayLink) { return NULL; }
	state->displayLink = [[state->canvas displayLinkWithTarget:state->delegate selector:@selector(frame:)] retain];
	if (!state->displayLink) { return "frames: could not create display link"; }
	state->frameGeneration = ++mehFrameGeneration;
	state->wakeQueued = NO;
	state->preferInput = NO;
	mehResetFrames(state);
	mehRefreshFrames(state);
	[state->displayLink addToRunLoop:mehClassMessage("NSRunLoop", "mainRunLoop") forMode:NSRunLoopCommonModes];
	return NULL;
}

void windowStopFrames(uint64_t handle)
{
	MehWindowState *state = mehStateForHandle(handle);
	if (!state) { return; }
	[state->displayLink invalidate];
	[state->displayLink release];
	state->displayLink = nil;
	state->wakeQueued = NO;
	mehResetFrames(state);
}

void windowRequestQuit(uint64_t handle)
{
	mehRequestQuit(mehStateForHandle(handle));
}

void windowResolveQuit(uint64_t handle, bool approve)
{
	@autoreleasepool {
		MehWindowState *state = mehStateForHandle(handle);
		if (state == NULL || !state->cleaning) { return; }
		state->quitRequested = NO;
		state->cleaning = NO;
		if (approve) {
			mehReleaseMouse(state);
			mehCloseGUIs(handle); windowStopFrames(handle);
			if (@available(macOS 26.0,*)) { [(MehCanvasView *)state->canvas shutdown]; }
			state->closed = YES;
			[state->window close];
		}
	}
}

static Event mehEventFromNative(NSEvent *nativeEvent)
{
	Event event = {0};
	switch ([nativeEvent type]) {
		case NSEventTypeMouseMoved:
		case NSEventTypeLeftMouseDragged:
		case NSEventTypeRightMouseDragged:
		case NSEventTypeOtherMouseDragged: event.Kind = 1; break;
		case NSEventTypeLeftMouseDown:
		case NSEventTypeRightMouseDown:
		case NSEventTypeOtherMouseDown: event.Kind = 2; break;
		case NSEventTypeLeftMouseUp:
		case NSEventTypeRightMouseUp:
		case NSEventTypeOtherMouseUp: event.Kind = 3; break;
		case NSEventTypeScrollWheel: event.Kind = 11; break;
		case NSEventTypeKeyDown: event.Kind = 4; event.Repeat=[nativeEvent isARepeat]; break;
		case NSEventTypeKeyUp: event.Kind = 5; break;
		case NSEventTypeFlagsChanged: event.Kind = 15; break;
		default: break;
	}
	event.Modifiers = [nativeEvent modifierFlags];
	if (event.Kind>=1 && event.Kind<=3) { event.Timestamp=[nativeEvent timestamp]; }
	if ((event.Kind >= 1 && event.Kind <= 3) || event.Kind == 11) {
		NSPoint point = [nativeEvent locationInWindow];
		NSView *view = [[nativeEvent window] contentView];
		point = [view convertPoint:point fromView:nil];
		NSRect bounds = [view bounds];
		event.PointX=point.x-bounds.origin.x;
		event.PointY=[view isFlipped]?point.y-bounds.origin.y:NSMaxY(bounds)-point.y;
		if (bounds.size.width > 0) {
			event.X = (point.x - bounds.origin.x) / bounds.size.width;
			event.Y = ([view isFlipped] ? point.y - bounds.origin.y : NSMaxY(bounds) - point.y) / bounds.size.width;
			if ([view isKindOfClass:objc_getClass("MehCanvasView")]) {
				if (@available(macOS 26.0,*)) {
					NSPoint scene=[(MehCanvasView *)view scenePoint:NSMakePoint(point.x-bounds.origin.x,
						[view isFlipped]?point.y-bounds.origin.y:NSMaxY(bounds)-point.y)];
					event.X=scene.x; event.Y=scene.y;
				}
			}
		}
	}
	if (event.Kind == 11) { event.ScrollX=[nativeEvent scrollingDeltaX]; event.ScrollY=[nativeEvent scrollingDeltaY]; }
	if (event.Kind == 2 || event.Kind == 3) { event.Code = [nativeEvent buttonNumber]; event.ClickCount=[nativeEvent clickCount]; }
	if (event.Kind == 4 || event.Kind == 5 || event.Kind == 15) { event.Code = [nativeEvent keyCode]; }
	return event;
}

static Event mehDispatchEvent(MehWindowState *state, NSEvent *nativeEvent)
{
	Event event = mehEventFromNative(nativeEvent);
	BOOL ownWindow = [nativeEvent window] == state->window;
	if (state->mouseCaptured && ownWindow && event.Kind==1) {
		if ([nativeEvent timestamp]<=state->captureSince) { return (Event){0}; }
		CGEventRef raw=[nativeEvent CGEvent];
		event.Kind=16;
		event.RelativeX=raw?CGEventGetIntegerValueField(raw,kCGMouseEventDeltaX):[nativeEvent deltaX];
		event.RelativeY=raw?CGEventGetIntegerValueField(raw,kCGMouseEventDeltaY):[nativeEvent deltaY];
		return event;
	}
	NSView *canvas = state->canvas ?: [state->window contentView];
	NSPoint point = [canvas convertPoint:[nativeEvent locationInWindow] fromView:nil];
	BOOL inside = ownWindow && NSPointInRect(point, [canvas bounds]);
	uint64_t resizeGeneration = state->resizeGeneration;
	NSInteger button = event.Kind >= 1 && event.Kind <= 3 ? [nativeEvent buttonNumber] : -1;
	if (event.Kind == 2 && button >= 0) { [state->pointerButtons removeIndex:button]; }
	[NSApp sendEvent:nativeEvent];
	if (state->closed || state->quitRequested || !ownWindow) { return (Event){0}; }
	BOOL admitted = button >= 0 && [state->pointerButtons containsIndex:button];
	if (event.Kind == 2) {
		// Dispatch can run the entire resize tracking loop before returning.
		if (!inside || [state->window inLiveResize] || resizeGeneration != state->resizeGeneration || button < 0) { return (Event){0}; }
		[state->pointerButtons addIndex:button];
	} else if (event.Kind == 3) {
		if (button >= 0) { [state->pointerButtons removeIndex:button]; }
		if (!admitted) { return (Event){0}; }
	} else if (event.Kind == 1) {
		if ([nativeEvent type] != NSEventTypeMouseMoved ? !admitted : !inside) { return (Event){0}; }
	} else if (event.Kind == 11 && !inside) { return (Event){0}; }
	if (event.Kind >= 1 && event.Kind <= 3) {
		[state->pointerEvent release]; state->pointerEvent = [nativeEvent retain];
	}
	return event;
}

static Event mehNextEventUntil(uint64_t handle, double deadline)
{
	@autoreleasepool {
		MehWindowState *state = mehStateForHandle(handle);
		Event event = {0};
		BOOL polled = NO;
		// Service display callbacks even while custom menu commands remain queued.
		CFRunLoopRunInMode((CFStringRef)NSDefaultRunLoopMode, 0, false);
		for (;;) {
			if (state == NULL || state->closed) { event.Kind = 6; return event; }
			if (state->quitRequested && !state->cleaning) {
				state->cleaning = YES;
				event.Kind = mehQuitRequest;
				return event;
			}
			if ([state->notifications count]) { uint64_t notification=[[state->notifications objectAtIndex:0] unsignedLongLongValue]; [state->notifications removeObjectAtIndex:0]; event.Kind=notification&255; event.Code=notification>>8; event.Timestamp=MonotonicTime(); return event; }
			uint64_t guiWake=mehTakeGUIWake(handle); if (guiWake) { event.Kind=14; event.Code=guiWake; event.Timestamp=MonotonicTime(); return event; }
			if (polled && deadline >= 0
 && MonotonicTime() >= deadline) { event.Kind = 10; return event; }
			polled = YES;
			mehRefreshFrames(state);
			if (state->pendingFrame && !state->preferInput) { return mehTakeFrame(state); }
			if ([state->commands count] != 0) {
				state->preferInput = NO;
				event.Kind = 7;
				event.Code = [[state->commands objectAtIndex:0] unsignedLongLongValue];
				[state->commands removeObjectAtIndex:0];
				return event;
			}
			NSApplication *app = mehClassMessage("NSApplication", "sharedApplication");
			double remaining = deadline < 0 ? -1 : fmax(0, deadline - MonotonicTime());
			NSDate *until = (state->pendingFrame || deadline == -2) ? mehClassMessage("NSDate", "distantPast") : remaining < 0 ?
				mehClassMessage("NSDate", "distantFuture") : [(id)objc_getClass("NSDate") dateWithTimeIntervalSinceNow:remaining];
			NSEvent *nativeEvent = [app nextEventMatchingMask:NSEventMaskAny
				untilDate:until inMode:NSDefaultRunLoopMode dequeue:YES];
			if (nativeEvent == nil) {
				if (state->pendingFrame) { return mehTakeFrame(state); }
				if (deadline == -2 || (deadline >= 0 && MonotonicTime() >= deadline)) { event.Kind = 10; return event; }
				continue;
			}
			if ([nativeEvent type] == NSEventTypeApplicationDefined && ([nativeEvent subtype] == 23119 || [nativeEvent subtype] == 23118)) { continue; }

if ([nativeEvent type] == NSEventTypeApplicationDefined && [nativeEvent subtype] == mehFrameWake) {
				if ([nativeEvent data1] == state->frameGeneration) { state->wakeQueued = NO; }
				continue;
			}

			// AppKit handles key equivalents first. Do not also emit KeyDown or send twice.
			if ([nativeEvent type] == NSEventTypeKeyDown &&
				[state->mainMenu performKeyEquivalent:nativeEvent]) { continue; }
			event = mehDispatchEvent(state, nativeEvent);
			if (state->closed || state->quitRequested) { event = (Event){0}; continue; }
			if (event.Kind != 0 && [nativeEvent window] == state->window) { state->preferInput = NO; return event; }
			event = (Event){0};
		}
	}
}

static Event mehNextEvent(uint64_t handle) { return mehNextEventUntil(handle, -1); }

void windowNext(uint64_t handle, double deadline, meh_ret_windowNext *out)
{
	Event event = mehNextEventUntil(handle, deadline);
	out->f0 = event.Kind;
	out->f1 = event.X;
	out->f2 = event.Y;
	out->f3 = event.Code;
	out->f4 = event.Modifiers;
	out->f5 = event.Timestamp;
	out->f6 = event.Delta;
	out->f7 = event.TargetTimestamp;
	out->f8=event.PointX; out->f9=event.PointY; out->f10=event.ScrollX; out->f11=event.ScrollY;
	out->f12=event.ClickCount; out->f13=event.Repeat;
	out->f14=event.RelativeX; out->f15=event.RelativeY;
}

void windowClose(uint64_t handle)
{
	@autoreleasepool {
		MehWindowState *state = mehStateForHandle(handle);
		if (state == NULL) { return; }
		mehReleaseMouse(state);
		mehCloseGUIs(handle); windowStopFrames(handle);
		[mehClassMessage("NSNotificationCenter", "defaultCenter") removeObserver:state->delegate];
		[[mehClassMessage("NSWorkspace", "sharedWorkspace") notificationCenter] removeObserver:state->delegate];
		mehWindowState = NULL;
		if (@available(macOS 26.0,*)) { [(MehCanvasView *)state->canvas shutdown]; }
		state->closed = YES;
		NSApplication *app = mehClassMessage("NSApplication", "sharedApplication");
		[app setDelegate:state->previousDelegate];
		[app setMainMenu:state->previousMenu];
		[app setServicesMenu:state->previousServices];
		[state->window setDelegate:nil];
		[state->window close];
		[state->window release];
		[state->canvas release]; [state->pointerEvent release];
		[state->pointerButtons release];
		[state->delegate release];
		[state->menus release];
		[state->commandIDs release];
		[state->commands release]; [state->notifications release];
		[state->mainMenu release];
		[state->previousMenu release];
		[state->previousServices release];
		[state->previousDelegate release];
		free(state);
	}
}

#include "canvas.m"

#include "../gui/native.m"

char *windowSetItemChecked(uint64_t handle,uint64_t menuID,uint64_t id,bool checked)
{
	MehWindowState *state=mehStateForHandle(handle); NSMenu *menu=[(state?state->menus:nil) objectForKey:mehNumber(menuID)]; if (!menu || state->closed) { return "invalid application or menu handle"; }
	for (NSMenuItem *item in [menu itemArray]) { if ([[item representedObject] unsignedLongLongValue]==id) { [item setState:checked?NSControlStateValueOn:NSControlStateValueOff]; return NULL; } }; return "unknown menu command";
}
