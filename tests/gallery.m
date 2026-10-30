#include "application.m"

static NSTimer *galleryQuitTimer, *galleryWatchdog;
bool GalleryNativeThread(void) { return [NSThread isMainThread]; }
void GalleryResize(uint64_t handle, double width, double height) {
	[mehStateForHandle(handle)->window setContentSize:NSMakeSize(width,height)];
}
void GalleryQueueQuit(uint64_t handle) {
	galleryQuitTimer = [[NSTimer scheduledTimerWithTimeInterval:2.0 repeats:NO block:^(NSTimer *timer) {
		(void)timer;
		MehWindowState *state = mehStateForHandle(handle);
		if (!state) return;
		[state->delegate requestQuit:nil];
	}] retain];
	galleryWatchdog = [[NSTimer scheduledTimerWithTimeInterval:15.0 repeats:NO block:^(NSTimer *timer) {
		(void)timer;
		MehWindowState *state = mehStateForHandle(handle);
		if (state) [state->window performClose:nil];
	}] retain];
}
void GalleryCancelTimers(void) {
	[galleryQuitTimer invalidate]; [galleryQuitTimer release]; galleryQuitTimer=nil;
	[galleryWatchdog invalidate]; [galleryWatchdog release]; galleryWatchdog=nil;
}
void GalleryCancelPicker(void) {
	NSTimer *cancel = [NSTimer timerWithTimeInterval:0.1 repeats:NO block:^(NSTimer *timer) {
		(void)timer;
		for (NSWindow *window in NSApp.windows)
			if ([window isKindOfClass:objc_getClass("NSOpenPanel")]) [(NSOpenPanel *)window cancel:nil];
	}];
	[[NSRunLoop mainRunLoop] addTimer:cancel forMode:NSModalPanelRunLoopMode];
}
