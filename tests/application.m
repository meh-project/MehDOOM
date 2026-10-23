// Include the production implementation once, with the compiler-generated ABI.
#include "../window/window.m"

void TestSelect(uint64_t handle, uint64_t menu, int64_t index)
{
	MehWindowState *state = mehStateForHandle(handle);
	NSMenu *native = [state->menus objectForKey:mehNumber(menu)];
	[native performActionForItemAtIndex:index];
}

bool TestVisible(uint64_t handle)
{
	MehWindowState *state = mehStateForHandle(handle);
	return state != NULL && [state->window isVisible];
}

void TestCloseButton(uint64_t handle)
{
	[mehStateForHandle(handle)->window performClose:nil];
}

static void mehTestPostKey(MehWindowState *state, NSString *key, NSUInteger flags, unsigned short code)
{
	NSEvent *event;
	// Runtime class dispatch also works with the newer SDK used by Meh's linker.
	SEL selector = @selector(keyEventWithType:location:modifierFlags:timestamp:windowNumber:context:characters:charactersIgnoringModifiers:isARepeat:keyCode:);
	event = ((id (*)(id, SEL, NSEventType, NSPoint, NSUInteger, NSTimeInterval, NSInteger,
		NSGraphicsContext *, NSString *, NSString *, BOOL, unsigned short))objc_msgSend)
		((id)objc_getClass("NSEvent"), selector, NSEventTypeKeyDown, NSZeroPoint, flags,
		0, [state->window windowNumber], nil, key, key, NO, code);
	[mehClassMessage("NSApplication", "sharedApplication") postEvent:event atStart:NO];
}

static void mehTestPump(NSTimeInterval seconds)
{
	NSDate *deadline = [[mehClassMessage("NSDate", "alloc") initWithTimeIntervalSinceNow:seconds] autorelease];
	NSApplication *app = mehClassMessage("NSApplication", "sharedApplication");
	while ([deadline timeIntervalSinceNow] > 0) {
		NSEvent *event = [app nextEventMatchingMask:NSEventMaskAny untilDate:deadline
			inMode:NSDefaultRunLoopMode dequeue:YES];
		if (event != nil) { [app sendEvent:event]; }
		[app updateWindows];
	}
}

static void mehTestAction(NSMenu *menu, SEL action)
{
	for (NSInteger i = 0; i < [menu numberOfItems]; i++) {
		if ([[menu itemAtIndex:i] action] == action) {
			[menu performActionForItemAtIndex:i];
			return;
		}
	}
}

static BOOL mehTestFullscreen(MehWindowState *state, NSMenu *menu, BOOL fullscreen)
{
	// The style flag and menu title can change before the transition completes.
	__block BOOL completed=NO;
	NSNotificationCenter *center=mehClassMessage("NSNotificationCenter","defaultCenter");
	id observer=[center addObserverForName:fullscreen?NSWindowDidEnterFullScreenNotification:NSWindowDidExitFullScreenNotification
		object:state->window queue:nil usingBlock:^(NSNotification *notification) { (void)notification; completed=YES; }];
	[state->window toggleFullScreen:nil];
	double deadline=MonotonicTime()+5;
	BOOL ready=NO;
	while (MonotonicTime()<deadline) {
		[menu update];
		[state->window validateMenuItem:[menu itemAtIndex:0]];
		BOOL entered=([state->window styleMask]&NSWindowStyleMaskFullScreen)!=0;
		BOOL titleReady=!fullscreen || [[[menu itemAtIndex:0] title] containsString:@"Exit"];
		if (completed && entered==fullscreen && titleReady) { ready=YES; break; }
		mehTestPump(.05);
	}
	[center removeObserver:observer];
	return ready;
}

static char *mehTestNativeMenus(MehWindowState *state)
{
	NSApplication *app = mehClassMessage("NSApplication", "sharedApplication");
	NSMenu *menu = [[state->mainMenu itemAtIndex:0] submenu];
	mehTestAction(menu, @selector(orderFrontStandardAboutPanel:));
	BOOL aboutVisible = NO;
	for (NSWindow *window in [app windows]) {
		if (window != state->window && [window isVisible]) {
			aboutVisible = YES;
			[window close];
		}
	}
	if (!aboutVisible) { return "About must open a native panel"; }
	if ([app servicesMenu] == nil) { return "install the Services menu"; }
	mehTestAction(menu, @selector(hide:));
	mehTestPump(0.2);
	BOOL hidden = [app isHidden];
	[app unhide:nil];
	// Validate these actions without changing other applications' visibility.
	BOOL hideOthers = NO, showAll = NO;
	for (NSMenuItem *item in [menu itemArray]) {
		if ([item action] == @selector(hideOtherApplications:)) { hideOthers = YES; }
		if ([item action] == @selector(unhideAllApplications:)) { showAll = YES; }
	}
	if (!hideOthers || !showAll) { return "install native Hide Others and Show All actions"; }
	[state->window makeKeyAndOrderFront:nil];
	[state->window makeMainWindow];
	[state->window makeKeyWindow];
	mehTestPump(0.2);
	if (!hidden || [app isHidden]) { return "Hide and Show All must preserve the main window"; }
	NSMenu *view = [[state->mainMenu itemAtIndex:1] submenu];
	// Background applications have no active responder for a nil-target item.
	[[view itemAtIndex:0] setTarget:state->window];
	[view update];
	if (!mehTestFullscreen(state,view,YES)) {
		return "enter native fullscreen";
	}
	[view update];
	[state->window validateMenuItem:[view itemAtIndex:0]];
	if (![[[view itemAtIndex:0] title] containsString:@"Exit"]) { return "validate fullscreen menu title"; }
	if (!mehTestFullscreen(state,view,NO)) {
		return "exit native fullscreen";
	}
	[view update];
	return NULL;
}

// Lifecycle assertions preserve command order while allowing platform notifications.
static Event mehTestNextCommand(uint64_t handle)
{
	double deadline=MonotonicTime()+2;
	for (;;) { Event event=mehNextEventUntil(handle,deadline); if (event.Kind<12 || event.Kind>14) { return event; } }
}

#define CHECK(condition, message) do { if (!(condition)) { failure = message; goto done; } } while (0)

char *NativeChecks(void)
{
	@autoreleasepool {
		char *failure = NULL;
		meh_ret_windowOpen opened = {0}, second = {0};
		meh_ret_windowAddMenu menu = {0}, submenu = {0};
		windowOpen("Native checks", 320, 240, false, &opened);
		if (opened.f1 != NULL) { return opened.f1; }
		uint64_t handle = opened.f0;
		MehWindowState *state = mehStateForHandle(handle);
		windowOpen("Second", 100, 100, false, &second);
		CHECK(second.f0 == 0 && second.f1 != NULL && mehWindowState == state, "reject a second live window");
		failure = mehTestNativeMenus(state);
		if (failure != NULL) { goto done; }
		windowAddMenu(handle, 0, "Commands", &menu);
		CHECK(menu.f1 == NULL, "add menu");
		windowAddMenu(handle, menu.f0, "Nested", &submenu);
		CHECK(submenu.f1 == NULL, "add submenu");
		CHECK(windowAddSeparator(handle, submenu.f0) == NULL, "add separator");
		CHECK(windowAddItem(handle, menu.f0, 0, "Invalid", "", 0) != NULL, "reject zero ID");
		CHECK(windowAddItem(handle, menu.f0, 10, "Custom", "i", NSEventModifierFlagCommand) == NULL, "add command");
		CHECK(windowAddItem(handle, submenu.f0, 10, "Duplicate", "", 0) != NULL, "reject duplicate ID");
		CHECK(windowAddItem(handle, submenu.f0, 11, "Conflict", "i", NSEventModifierFlagCommand) != NULL, "reject shortcut conflict across menus");
		CHECK(windowAddItem(handle, menu.f0, 11, "Quit conflict", "q", NSEventModifierFlagCommand) != NULL, "reserve Command-Q");
		CHECK(windowAddItem(handle, menu.f0, 11, "Fullscreen conflict", "f", NSEventModifierFlagControl | NSEventModifierFlagCommand) != NULL, "reserve fullscreen shortcut");
		CHECK(windowAddItem(handle, menu.f0, 11, "Bad key", "two", 0) != NULL, "reject multiple character key");
		CHECK(windowAddItem(handle, menu.f0, 11, "Bad flags", "a", 1) != NULL, "reject unknown modifiers");
		CHECK(windowAddItem(handle, menu.f0, 12, "Shifted", "i", NSEventModifierFlagCommand | NSEventModifierFlagShift) == NULL, "add shifted shortcut");
		CHECK(windowAddItem(handle, submenu.f0, 13, "Capital conflict", "I", NSEventModifierFlagCommand) != NULL, "normalise capital shortcut conflicts");
		CHECK(windowAddItem(handle, menu.f0, 14, "Expanded key", "İ", NSEventModifierFlagCommand) != NULL, "reject expanded lowercase equivalents");
		CHECK(windowAddItem(handle, submenu.f0, 20, "Nested command", "", 0) == NULL, "add nested command");
		TestSelect(handle, menu.f0, 1);
		TestSelect(handle, submenu.f0, 1);
		Event event = mehTestNextCommand(handle);
		CHECK(event.Kind == 7 && event.Code == 10, "deliver menu command");
		event = mehTestNextCommand(handle);
		CHECK(event.Kind == 7 && event.Code == 20, "deliver nested menu commands in order");
		mehTestPostKey(state, @"i", NSEventModifierFlagCommand, 34);
		mehTestPostKey(state, @"x", 0, 7);
		event = mehTestNextCommand(handle);
		CHECK(event.Kind == 7 && event.Code == 10, "deliver custom shortcut");
		event = mehTestNextCommand(handle);
		CHECK(event.Kind == 4 && event.Code == 7, "consume shortcut without duplicate KeyDown");
		mehTestPostKey(state, @"q", NSEventModifierFlagCommand, 12);
		event = mehTestNextCommand(handle);
		CHECK(event.Kind == mehQuitRequest && TestVisible(handle), "defer Command-Q closure");
		windowRequestQuit(handle);
		CHECK(state->cleaning && state->quitRequested, "coalesce requests during cleanup");
		windowResolveQuit(handle, false);
		CHECK(!state->closed && !state->quitRequested && !state->cleaning && TestVisible(handle), "cancel shutdown");
		[mehClassMessage("NSApplication", "sharedApplication") terminate:nil];
		CHECK(mehTestNextCommand(handle).Kind == mehQuitRequest && TestVisible(handle), "defer native application termination");
		windowResolveQuit(handle, false);
		TestCloseButton(handle);
		CHECK(mehTestNextCommand(handle).Kind == mehQuitRequest && TestVisible(handle), "defer close button");
		windowResolveQuit(handle, true);
		CHECK(mehTestNextCommand(handle).Kind == 6 && !TestVisible(handle), "approve shutdown");
		windowOpen("Still owned", 100, 100, false, &second);
		CHECK(second.f1 != NULL, "retain sole ownership until Close");
	done:
		windowClose(handle);
		windowClose(handle);
		if (failure == NULL) {
			windowOpen("Reopen", 320, 240, false, &second);
			if (second.f1 != NULL) { return second.f1; }
			if (mehTestNextCommand(handle).Kind != 6 || windowAddSeparator(handle, menu.f0) == NULL) {
				failure = "reject stale application and menu handles";
			}
			windowClose(handle);
			if (!TestVisible(second.f0)) { failure = "stale Close must not close the new application"; }
			windowClose(second.f0);
		}
		return failure;
	}
}
