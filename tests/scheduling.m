#include "canvas.m"

char *NativeSchedulingChecks(void)
{
	@autoreleasepool {
		char *failure = NULL;
		meh_ret_windowOpen opened = {0};
		windowOpen("Scheduling checks", 320, 240, false, &opened);
		if (opened.f1) { return opened.f1; }
		uint64_t h = opened.f0;
		MehWindowState *s = mehStateForHandle(h);
		CHECK(canvasOpen(h) == NULL && windowStartFrames(h) == NULL, "start frames");
		// Remove the real link from its run loop; inject its timing deterministically.
		[s->displayLink removeFromRunLoop:mehClassMessage("NSRunLoop", "mainRunLoop") forMode:NSRunLoopCommonModes];
		mehRecordFrame(s, 10, 10.02);
		mehRecordFrame(s, 11, 11.03);
		CHECK(s->pendingFrame && s->wakeQueued, "coalesce callbacks and wakes");
		Event e = mehNextEventUntil(h, MonotonicTime() + .2);
		CHECK(e.Kind == 9 && e.Timestamp == 11 && e.TargetTimestamp == 11.03 && e.Delta == 0, "newest initial timing");
		mehRecordFrame(s, 15, 15.02);
		[s->commands addObject:mehNumber(71)];
		[s->commands addObject:mehNumber(72)];
		e = mehNextEventUntil(h, MonotonicTime() + .2);
		CHECK(e.Kind == 7 && e.Code == 71 && e.Timestamp == 0, "input after frame");
		e = mehNextEventUntil(h, MonotonicTime() + .2);
		CHECK(e.Kind == 9 && e.Delta == 4, "elapsed rendering stall retained");
		mehRecordFrame(s, 16, 16.02);
		mehTestPostKey(s, @"x", 0, 7);
		e = mehNextEventUntil(h, MonotonicTime() + .2);
		CHECK(e.Kind == 7 && e.Code == 72, "alternate menu delivery");
		e = mehNextEventUntil(h, MonotonicTime() + .2);
		CHECK(e.Kind == 9 && e.Delta == 1, "frame under menu backlog");
		mehRecordFrame(s, 17, 17.02);
		e = mehNextEventUntil(h, MonotonicTime() + .2);
		CHECK(e.Kind == 4 && e.Code == 7, "input under frame backlog");
		windowRequestQuit(h);
		e = mehNextEventUntil(h, MonotonicTime() + .2);
		CHECK(e.Kind == mehQuitRequest && s->pendingFrame, "quit priority");
		windowResolveQuit(h, false);
		[s->window orderOut:nil];
		mehRefreshFrames(s);
		CHECK(s->suspended && !s->pendingFrame && !s->hasBaseline, "hidden window resets timing");
		mehRecordFrame(s, 100, 100.02);
		CHECK(!s->pendingFrame, "hidden callbacks ignored");
		[s->window orderFront:nil];
		mehRefreshFrames(s);
		mehRecordFrame(s, 101, 101.02);
		e = mehNextEventUntil(h, MonotonicTime() + .2);
		CHECK(e.Kind == 9 && e.Delta == 0, "resume excludes hidden time");
		s->sleeping = YES;
		mehRefreshFrames(s);
		CHECK(!s->hasBaseline && s->suspended, "sleep suspension");
		s->sleeping = NO;
		mehRefreshFrames(s);
		NSSize size = [s->canvas frame].size;
		[s->canvas setFrameSize:NSZeroSize];
		CHECK(s->suspended, "zero size suspension");
		[s->canvas setFrameSize:size];
		CHECK(!s->suspended && !s->hasBaseline, "size resume resets baseline");
		mehRecordFrame(s, 200, 200.02);
		windowStopFrames(h);
		CHECK(!s->pendingFrame && !s->displayLink, "stop discards timing");
		mehTestPostKey(s, @"x", 0, 7);
		e = mehNextEventUntil(h, -2);
		CHECK(e.Kind == 4 && e.Code == 7, "zero poll filters stale wakes before input");
		e = mehNextEventUntil(h, MonotonicTime() + .01);
		CHECK(e.Kind == 10, "stale wakes filtered");
		CHECK(windowStartFrames(h) == NULL, "restart scheduling");
		[s->displayLink removeFromRunLoop:mehClassMessage("NSRunLoop", "mainRunLoop") forMode:NSRunLoopCommonModes];
		mehRecordFrame(s, 300, 300.02);
		e = mehNextEventUntil(h, MonotonicTime() + .2);
		CHECK(e.Kind == 9 && e.Delta == 0, "restart resets timing");
		windowRequestQuit(h);
		mehNextEvent(h);
		windowResolveQuit(h, true);
		CHECK(s->displayLink == nil && !s->pendingFrame && mehNextEvent(h).Kind == 6, "shutdown invalidates scheduling");
	done:
		windowClose(h);
		return failure;
	}
}

char *AnimationPixel(uint64_t handle, bool green)
{
	@autoreleasepool {
		MehWindowState *state = mehStateForHandle(handle);
		id<MTLTexture> target = mehTestTarget(state->canvas, 320, 240);
		char *e = [state->canvas renderTo:target drawable:nil];
		if (!e) { e = [state->canvas wait]; }
		BOOL matches = !e && mehTestPixel(target, 32, 32, green ? 0 : 255, green ? 255 : 0, 0);
		[target release];
		return matches ? NULL : "animation GPU snapshot pixel mismatch";
	}
}
