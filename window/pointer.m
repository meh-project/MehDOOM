// Included after the application state and handle lookup in window.m.
// Capture never changes the ordinary scene-coordinate mouse event interface.
static void mehReleaseMouse(MehWindowState *state)
{
	if (!state || !state->mouseCaptured) { return; }
	state->mouseCaptured=NO;
	CGError result=CGAssociateMouseAndMouseCursorPosition(true);
	if (result!=kCGErrorSuccess) { NSLog(@"mehdoom: could not reconnect pointer (%d)",result); }
	[(id)objc_getClass("NSCursor") unhide];
	result=CGWarpMouseCursorPosition(state->mouseRestore);
	if (result!=kCGErrorSuccess) { NSLog(@"mehdoom: could not restore pointer position (%d)",result); }
	[state->pointerButtons removeAllIndexes];
}

static char *mehCaptureMouse(MehWindowState *state)
{
	CGEventRef current=CGEventCreate(NULL);
	if (!current) { return "mouse: could not read pointer position"; }
	state->mouseRestore=CGEventGetLocation(current); CFRelease(current);
	NSView *view=state->canvas;
	NSPoint centre=[view convertPoint:NSMakePoint(NSMidX([view bounds]),NSMidY([view bounds])) toView:nil];
	centre=[state->window convertPointToScreen:centre];
	NSArray *screens=[(id)objc_getClass("NSScreen") screens];
	if (![screens count]) { return "mouse: no screen is available"; }
	double desktopTop=NSMaxY([[screens objectAtIndex:0] frame]);
	CGError result=CGWarpMouseCursorPosition(CGPointMake(centre.x,desktopTop-centre.y));
	if (result!=kCGErrorSuccess) { return "mouse: could not centre pointer"; }
	result=CGAssociateMouseAndMouseCursorPosition(false);
	if (result!=kCGErrorSuccess) {
		CGWarpMouseCursorPosition(state->mouseRestore);
		return "mouse: could not enable relative motion";
	}
	state->mouseCaptured=YES; state->captureSince=MonotonicTime();
	[state->pointerButtons removeAllIndexes];
	[(id)objc_getClass("NSCursor") hide];
	return NULL;
}

char *windowMouseCapture(uint64_t handle,bool captured)
{
	@autoreleasepool {
		MehWindowState *state=mehStateForHandle(handle);
		if (!state || state->closed) { return "mouse: application is closed or invalid"; }
		if (!captured) { mehReleaseMouse(state); return NULL; }
		if (state->mouseCaptured) { return NULL; }
		if (!state->canvas || ![state->window isKeyWindow] || ![NSApp isActive] || ![state->window isVisible] || [state->window isMiniaturized]) {
			return "mouse: capture requires an active, visible game window";
		}
		return mehCaptureMouse(state);
	}
}

bool windowMouseCaptured(uint64_t handle)
{
	MehWindowState *state=mehStateForHandle(handle); return state && !state->closed && state->mouseCaptured;
}

bool windowFullscreen(uint64_t handle)
{
	MehWindowState *state=mehStateForHandle(handle);
	if (!state || state->closed) { return false; }
	return state->fullscreenChanging?state->fullscreenTarget:([state->window styleMask]&NSWindowStyleMaskFullScreen)!=0;
}

char *windowToggleFullscreen(uint64_t handle)
{
	@autoreleasepool {
		MehWindowState *state=mehStateForHandle(handle);
		if (!state || state->closed) { return "fullscreen: application is closed or invalid"; }
		if (!state->fullscreenChanging) {
			state->fullscreenTarget=([state->window styleMask]&NSWindowStyleMaskFullScreen)==0;
			state->fullscreenChanging=YES;
			[state->window toggleFullScreen:nil];
		}
		return NULL;
	}
}
