#include "canvas.m"

// Catch keys reaching AppKit's fallback responder without playing alert sounds.
@interface MehKeyFallback : NSResponder {
@public
	NSUInteger downs, ups;
}
@end
@implementation MehKeyFallback
- (void)keyDown:(NSEvent *)event { (void)event; downs++; }
- (void)keyUp:(NSEvent *)event { (void)event; ups++; }
@end

static NSEvent *mehKeyboardEvent(MehWindowState *state, NSEventType kind, NSString *text, unsigned short code, BOOL repeat)
{
	SEL selector=@selector(keyEventWithType:location:modifierFlags:timestamp:windowNumber:context:characters:charactersIgnoringModifiers:isARepeat:keyCode:);
	return ((id (*)(id,SEL,NSEventType,NSPoint,NSUInteger,NSTimeInterval,NSInteger,NSGraphicsContext *,NSString *,NSString *,BOOL,unsigned short))objc_msgSend)
		((id)objc_getClass("NSEvent"),selector,kind,NSZeroPoint,NSEventModifierFlagShift,0,[state->window windowNumber],nil,text,text,repeat,code);
}

char *NativeKeyboardChecks(void)
{
	@autoreleasepool {
		char *failure=NULL;
		meh_ret_windowOpen opened={0}; windowOpen("Keyboard checks",320,240,false,&opened);
		if (opened.f1) { return opened.f1; }
		uint64_t h=opened.f0; MehWindowState *state=mehStateForHandle(h);
		NSResponder *originalNext=nil;
		MehKeyFallback *fallback=nil;
		NSTextView *editor=nil;
		CHECK(canvasOpen(h)==NULL,"initialise keyboard canvas");
		CHECK([state->window firstResponder]==state->canvas,"canvas must initially receive native keyboard input");
		[state->window makeKeyWindow];
		originalNext=[[state->canvas nextResponder] retain];
		fallback=[[MehKeyFallback alloc] init];
		[state->canvas setNextResponder:fallback];
		NSString *keys[]={@"\uF702",@"\uF703",@"\uF700",@"\uF701",@"\r",@"\033"};
		unsigned short codes[]={123,124,126,125,36,53};
		for (int i=0;i<6;i++) {
			NSEvent *native=mehKeyboardEvent(state,NSEventTypeKeyDown,keys[i],codes[i],YES);
			Event event=mehDispatchEvent(state,native);
			CHECK(event.Kind==4 && event.Code==codes[i] && event.Repeat && event.Modifiers==NSEventModifierFlagShift,"deliver key presses and repeats to Meh");
			event=mehDispatchEvent(state,mehKeyboardEvent(state,NSEventTypeKeyUp,keys[i],codes[i],NO));
			CHECK(event.Kind==5 && event.Code==codes[i],"deliver key releases to Meh");
		}
		CHECK(fallback->downs==0 && fallback->ups==0,"canvas keys must not reach the unhandled-key responder");
		Event modifiers=mehDispatchEvent(state,mehKeyboardEvent(state,NSEventTypeFlagsChanged,@"",56,NO));
		CHECK(modifiers.Kind==15 && modifiers.Code==56 && modifiers.Modifiers==NSEventModifierFlagShift,"deliver modifier-key changes without renumbering existing events");
		[state->canvas setNextResponder:originalNext];
		meh_ret_windowAddMenu menu={0}; windowAddMenu(h,0,"Keyboard commands",&menu);
		CHECK(!menu.f1 && windowAddItem(h,menu.f0,42,"Inspect","i",NSEventModifierFlagCommand)==NULL,"configure native shortcut");
		mehTestPostKey(state,@"i",NSEventModifierFlagCommand,34);
		Event command=mehTestNextCommand(h);
		CHECK(command.Kind==7 && command.Code==42,"menu shortcuts retain precedence over canvas keys");
		editor=[mehClassMessage("NSTextView","alloc") initWithFrame:NSMakeRect(0,0,100,40)];
		[state->canvas addSubview:editor];
		CHECK([state->window makeFirstResponder:editor],"focus a native text editor");
		CHECK(canvasOpen(h)==NULL && [state->window firstResponder]==editor,"reusing the canvas must preserve editor focus");
		mehDispatchEvent(state,mehKeyboardEvent(state,NSEventTypeKeyDown,@"a",0,NO));
		CHECK([[editor string] isEqualToString:@"a"],"focused native editors retain text input");
	done:
		if (originalNext) { [state->canvas setNextResponder:originalNext]; [originalNext release]; }
		[state->window makeFirstResponder:state->canvas];
		[editor removeFromSuperview]; [editor release]; [fallback release]; windowClose(h);
		return failure;
	}
}
