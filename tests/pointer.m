#import <CoreGraphics/CoreGraphics.h>
static CGError pointerTestAssociate(boolean_t connected);
static CGError pointerTestWarp(CGPoint point);
#define CGAssociateMouseAndMouseCursorPosition pointerTestAssociate
#define CGWarpMouseCursorPosition pointerTestWarp
#include "canvas.m"
#undef CGAssociateMouseAndMouseCursorPosition
#undef CGWarpMouseCursorPosition

static int associationCalls, warpCalls;
static BOOL connected=YES, failAssociation=NO, failWarp=NO;
static CGPoint lastWarp;
static CGError pointerTestAssociate(boolean_t value)
{
	associationCalls++; if (failAssociation) { return kCGErrorFailure; }; connected=value; return kCGErrorSuccess;
}
static CGError pointerTestWarp(CGPoint point)
{
	warpCalls++; if (failWarp) { return kCGErrorFailure; }; lastWarp=point; return kCGErrorSuccess;
}

@interface MehRelativeTestEvent : NSEvent {
@public
	NSWindow *target;
	CGEventRef raw;
	double time;
}
@end
@implementation MehRelativeTestEvent
- (NSEventType)type { return NSEventTypeMouseMoved; }
- (NSWindow *)window { return target; }
- (NSPoint)locationInWindow { return NSMakePoint(-100,-100); }
- (NSEventModifierFlags)modifierFlags { return 0; }
- (NSTimeInterval)timestamp { return time; }
- (CGEventRef)CGEvent { return raw; }
- (void)dealloc { if (raw) { CFRelease(raw); }; [super dealloc]; }
@end

char *NativePointerChecks(void)
{
	@autoreleasepool {
		char *failure=NULL; meh_ret_windowOpen opened={0};
		windowOpen("Pointer checks",320,240,false,&opened); if (opened.f1) { return opened.f1; }
		uint64_t h=opened.f0; MehWindowState *state=mehStateForHandle(h);
		CHECK(canvasOpen(h)==NULL,"initialise pointer canvas");
		CHECK(windowMouseCapture(0,true)!=NULL,"reject invalid capture handle");
		if (![NSApp isActive] || ![state->window isKeyWindow]) { CHECK(windowMouseCapture(h,true)!=NULL,"never capture from an inactive window"); }
		CHECK(windowMouseCapture(h,false)==NULL && associationCalls==0,"releasing an uncaptured pointer is idempotent");
		// Test the lifecycle with mocked Quartz calls, without moving or
		// disconnecting the user's actual pointer or activating the test window.
		CHECK(mehCaptureMouse(state)==NULL && state->mouseCaptured && !connected,"capture disconnects pointer tracking");
		CGPoint original=state->mouseRestore;
		CHECK(windowMouseCapture(h,true)==NULL && associationCalls==1,"repeated capture does not unbalance pointer state");
		MehRelativeTestEvent *motion=[[[MehRelativeTestEvent alloc] init] autorelease]; motion->target=state->window;
		motion->raw=CGEventCreateMouseEvent(NULL,kCGEventMouseMoved,CGPointZero,kCGMouseButtonLeft);
		CHECK(motion->raw!=NULL,"create relative motion fixture");
		CGEventSetIntegerValueField(motion->raw,kCGMouseEventDeltaX,17); CGEventSetIntegerValueField(motion->raw,kCGMouseEventDeltaY,-3);
		motion->time=state->captureSince-1;
		CHECK(mehDispatchEvent(state,motion).Kind==0,"discard queued motion from before capture");
		motion->time=state->captureSince+1;
		Event event=mehDispatchEvent(state,motion);
		CHECK(event.Kind==16 && event.RelativeX==17 && event.RelativeY==-3,"relative motion ignores absolute cursor bounds and preserves both deltas");
		[state->delegate windowDidResignKey:nil];
		CHECK(!windowMouseCaptured(h) && connected && CGPointEqualToPoint(lastWarp,original),"focus loss reconnects and restores the pointer");
		int released=associationCalls; [state->delegate windowDidResignKey:nil];
		CHECK(associationCalls==released,"repeated focus loss releases only once");
		CHECK(mehCaptureMouse(state)==NULL,"capture before application deactivation");
		state->wakeQueued=YES; [state->delegate applicationDidResignActive:nil];
		CHECK(!state->mouseCaptured && connected && !state->wakeQueued,"application deactivation releases capture and stale frame wakes even if the window stays key");
		[state->delegate applicationDidBecomeActive:nil];
		CHECK([[state->notifications lastObject] unsignedLongLongValue]==(13|(1<<8)) && !state->mouseCaptured,"application reactivation delivers focus return without recapturing the pointer");
		failWarp=YES; CHECK(mehCaptureMouse(state)!=NULL && !state->mouseCaptured,"failed warp leaves capture disabled"); failWarp=NO;
		failAssociation=YES; CHECK(mehCaptureMouse(state)!=NULL && !state->mouseCaptured,"failed disconnection leaves capture disabled"); failAssociation=NO;
		CHECK(mehCaptureMouse(state)==NULL,"recapture after focus return");
		[state->delegate sleepChanged:[(id)objc_getClass("NSNotification") notificationWithName:NSWorkspaceWillSleepNotification object:nil]];
		CHECK(!state->mouseCaptured && connected,"sleep always releases capture");
		[state->delegate sleepChanged:[(id)objc_getClass("NSNotification") notificationWithName:NSWorkspaceDidWakeNotification object:nil]];
		CHECK(!state->mouseCaptured,"waking never automatically recaptures");
		CHECK(windowStartFrames(h)==NULL && mehCaptureMouse(state)==NULL,"start scheduling and capture before minimising");
		[state->window miniaturize:nil]; mehTestPump(.2); mehRefreshFrames(state);
		CHECK([state->window isMiniaturized],"native window enters minimised state");
		CHECK(state->suspended,"minimisation suspends frame scheduling");
		CHECK(!state->mouseCaptured && connected,"minimisation releases capture");
		[state->window deminiaturize:nil]; mehTestPump(.2); mehRefreshFrames(state);
		CHECK(![state->window isMiniaturized] && !state->suspended && !state->mouseCaptured,"restoring the window resumes scheduling without recapturing");
		windowStopFrames(h);
		state->fullscreenChanging=YES; state->fullscreenTarget=YES;
		CHECK(windowFullscreen(h),"fullscreen query reports the requested transition target"); state->fullscreenChanging=NO;
		state->fullscreenChanging=YES; [state->delegate windowDidFailToEnterFullScreen:state->window];
		CHECK(!state->fullscreenChanging && !windowFullscreen(h),"failed fullscreen entry restores actual window state");
		state->fullscreenChanging=YES; [state->delegate windowDidFailToExitFullScreen:state->window];
		CHECK(!state->fullscreenChanging,"failed fullscreen exit permits later transitions");
		CHECK(windowToggleFullscreen(0)!=NULL,"reject fullscreen on an invalid application");
		CHECK(mehCaptureMouse(state)==NULL,"capture before shutdown");
		windowRequestQuit(h); CHECK(mehTestNextCommand(h).Kind==8,"defer shutdown normally"); windowResolveQuit(h,true);
		CHECK(!state->mouseCaptured && connected,"approved shutdown releases capture before closing");
	done:
		failAssociation=NO; failWarp=NO; windowClose(h);
		if (!failure && !connected) { failure="cleanup did not reconnect the pointer"; }
		return failure;
	}
}
