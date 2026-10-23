#include "../window/window.m"

void NativeEditorInsert(uint64_t h,char *text)
{
	@autoreleasepool {
		MehGUIEditor *editor=mehGUIEditor(h); if (!editor) { return; }
		[editor->undo beginUndoGrouping]; [editor->view insertText:mehString(text) replacementRange:[editor->view selectedRange]]; [editor->view breakUndoCoalescing]; [editor->undo endUndoGrouping];
	}
}
void NativeEditorMark(uint64_t h,char *text)
{
	@autoreleasepool { MehGUIEditor *editor=mehGUIEditor(h); if (editor) { [editor->view setMarkedText:mehString(text) selectedRange:NSMakeRange([mehString(text) length],0) replacementRange:[editor->view selectedRange]]; } }
}
void NativeEditorReturn(uint64_t h,bool command)
{
	@autoreleasepool { MehGUIEditor *editor=mehGUIEditor(h); if (!editor) { return; }; if (command && editor->multiline) { [editor->view unmarkText]; editor->submit=YES; [editor changed]; } else { [editor->view insertNewline:nil]; } }
}
int64_t NativeEditorSelectionLength(uint64_t h) { MehGUIEditor *editor=mehGUIEditor(h); return editor?[editor->view selectedRange].length:0; }
bool NativeEditorStable(uint64_t h)
{
	@autoreleasepool {
		MehGUIEditor *editor=mehGUIEditor(h); if (!editor) { return false; }
		double geometry[]={editor->logical.origin.x,editor->logical.origin.y,editor->logical.size.width,editor->logical.size.height,editor->clip.origin.x,editor->clip.origin.y,editor->clip.size.width,editor->clip.size.height};
		meh_list g={0},c={0}; g.length=8; g.items=(int64_t *)geometry; c.length=4; c.items=(int64_t *)editor->colour;
		if ([editor raster]) { return false; }; uint64_t texture=editor->texture;
		[editor->gui->messages removeAllObjects]; editor->queued=NO;
		for (int i=0;i<5;i++) { if ([editor configure:1 geometry:&g font:editor->fontSize colour:&c flags:24 placeholder:editor->placeholder] || [editor raster]) { return false; } }
		return editor->texture==texture && ![editor->gui->messages count];
	}
}

bool NativeEditorClipboard(uint64_t h)
{
	@autoreleasepool {
		MehGUIEditor *editor=mehGUIEditor(h); if (!editor) { return false; }
		NSPasteboard *board=mehClassMessage("NSPasteboard","generalPasteboard"); NSMutableArray *saved=mehClassMessage("NSMutableArray","array");
		for (NSPasteboardItem *item in [board pasteboardItems]) {
			NSPasteboardItem *copy=[[mehClassMessage("NSPasteboardItem","alloc") init] autorelease];
			for (NSString *type in [item types]) { NSData *data=[item dataForType:type]; if (data) { [copy setData:data forType:type]; } }; [saved addObject:copy];
		}
		NSString *text=[[editor->view string] copy]; NSRange selection=[editor->view selectedRange]; BOOL result=NO;
		guiEditorSetText(h,"Clipboard 日本"); guiEditorSelect(h,0,9); guiEditorCommand(h,2);
		if ([[board stringForType:NSPasteboardTypeString] isEqualToString:@"Clipboard"]) {
			guiEditorSetText(h,""); guiEditorCommand(h,4); result=[[editor->view string] isEqualToString:@"Clipboard"];
		}
		[board clearContents]; if ([saved count]) { [board writeObjects:saved]; }
		guiEditorSetText(h,(char *)[text UTF8String]); [editor->view setSelectedRange:selection]; [text release]; return result;
	}
}
bool NativeEditorGeometry(uint64_t h)
{
	@autoreleasepool {
		MehGUIEditor *editor=mehGUIEditor(h); if (!editor || [editor->proxy isHidden]) { return false; }
		NSRect candidate=[editor->view firstRectForCharacterRange:NSMakeRange([editor->view selectedRange].location,0) actualRange:NULL];
		NSRect screen=[[editor->view window] convertRectToScreen:[mehGUIView(editor->gui) convertRect:editor->points toView:nil]];
		return isfinite(candidate.origin.x) && isfinite(candidate.origin.y) && candidate.size.height>0 && candidate.size.height<editor->fontSize*3 && candidate.origin.x>=NSMinX(screen)-2 && candidate.origin.x<=NSMaxX(screen)+2 && candidate.origin.y>=NSMinY(screen)-2 && candidate.origin.y<=NSMaxY(screen)+2;
	}
}

bool NativeAXCheck(uint64_t h,uint64_t widget,char *role,char *label,bool enabled,bool selected)
{
	@autoreleasepool {
		MehGUIState *gui=mehGUI(h); if (!gui) { return false; }; MehGUIAccessibility *element=[gui->accessibility objectForKey:mehNumber(widget)];
		return element && [[element accessibilityRole] isEqualToString:mehAXRole(mehString(role))] && [[element accessibilityLabel] isEqualToString:mehString(label)] && [element isAccessibilityEnabled]==enabled && [element isAccessibilitySelected]==selected && [element accessibilityFrame].size.width>0 && [element accessibilityParent]!=nil;
	}
}
bool NativeAXAction(uint64_t h,uint64_t widget,char *action)
{
	@autoreleasepool {
		MehGUIState *gui=mehGUI(h); if (!gui) { return false; }; MehGUIAccessibility *element=[gui->accessibility objectForKey:mehNumber(widget)];
		if (!strcmp(action,"press")) { return [element accessibilityPerformPress]; }; if (!strcmp(action,"increment")) { return [element accessibilityPerformIncrement]; }; if (!strcmp(action,"focus")) { [element setAccessibilityFocused:YES]; return YES; }; return NO;
	}
}
bool NativeAXEditor(uint64_t h)
{
	MehGUIEditor *editor=mehGUIEditor(h); return editor && [[editor->view accessibilityRole] isEqualToString:editor->multiline?NSAccessibilityTextAreaRole:NSAccessibilityTextFieldRole] && [editor->view accessibilityParent]!=nil;
}
bool NativeAXReleased(uint64_t h,uint64_t widget)
{
	MehGUIState *gui=mehGUI(h); MehGUIAccessibility *element=[[gui->accessibility objectForKey:mehNumber(widget)] retain]; guiNativeClose(h); BOOL safe=![element accessibilityPerformPress] && [element accessibilityParent]==nil; [element release]; return safe;
}

bool NativeWindowNotifications(uint64_t h)
{
	@autoreleasepool {
		MehWindowState *state=mehStateForHandle(h); if (!state) { return false; }
		mehNotifyViewport(state->canvas); [state->delegate windowDidResignKey:nil]; BOOL viewport=NO, inactive=NO, wake=NO;
		for (int i=0;i<200;i++) { Event event=mehNextEventUntil(h,-2); if (event.Kind==14) { wake=YES; }; if (event.Kind==12) { viewport=YES; }; if (event.Kind==13 && event.Code==0) { inactive=YES; }; if (event.Kind==10) { break; } }; return viewport&&inactive&&wake;
	}
}

int64_t NativeForeignDrag(uint64_t h,int64_t kind,double x,double y,char *text,char *file)
{
	@autoreleasepool {
		MehGUIState *gui=mehGUI(h); NSPasteboard *board=mehClassMessage("NSPasteboard","pasteboardWithUniqueName"); NSMutableArray *files=mehClassMessage("NSMutableArray","array"); if (file && *file) { [files addObject:mehString(file)]; }
		char *error=NULL; NSArray *items=mehDragItems(mehString(text),files,&error); if (error) { [board releaseGlobally]; return -1; }; [board writeObjects:items]; mehPrepareDrop(gui,board,0); [board releaseGlobally]; return mehRouteDrag(gui,kind,NSMakePoint(x,y),3);
	}
}
char *NativeTransferFile(void)
{
	NSString *path=[NSTemporaryDirectory() stringByAppendingPathComponent:[@"gooey-native-transfer-" stringByAppendingString:[[mehClassMessage("NSUUID","UUID") UUIDString] stringByAppendingString:@".txt"]]]; [@"Transfer" writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:NULL]; return (char *)[path UTF8String];
}
void NativeRemoveTransferFile(char *file) { [mehClassMessage("NSFileManager","defaultManager") removeItemAtPath:mehString(file) error:NULL]; }

bool NativeAXHidden(uint64_t h,uint64_t widget)
{
	MehGUIState *gui=mehGUI(h); MehGUIAccessibility *element=[[gui->accessibility objectForKey:mehNumber(widget)] retain]; [gui->accessibility removeObjectForKey:mehNumber(widget)]; BOOL safe=![element isAccessibilityElement] && ![element accessibilityPerformPress] && [element accessibilityParent]==nil; [element release]; return safe;
}
void NativeEditorFocus(uint64_t h)
{
	MehGUIEditor *editor=mehGUIEditor(h); if (editor) { [[editor->view window] makeFirstResponder:editor->view]; }
}

// Model a native caller using x28 for its own callback state. A direct call
// into Meh must not replace it with the coroutine's stack-limit register.
__attribute__((noinline)) int64_t NativeCallbackRoute(uint64_t h)
{
	return mehRouteDrag(mehGUI(h),8,NSMakePoint(30,30),3);
}
#if defined(__aarch64__)
__attribute__((naked)) bool NativeDragCallbackRegister(uint64_t h)
{
	__asm__ volatile(
		"stp x29, x30, [sp, #-32]!\n"
		"str x28, [sp, #16]\n"
		"mov x29, sp\n"
		"add x28, sp, #1, lsl #12\n"
		"bl _NativeCallbackRoute\n"
		"add x9, sp, #1, lsl #12\n"
		"cmp x28, x9\n"
		"cset w0, eq\n"
		"ldr x28, [sp, #16]\n"
		"ldp x29, x30, [sp], #32\n"
		"ret\n");
}
#else
bool NativeDragCallbackRegister(uint64_t h) { return NativeCallbackRoute(h)==0; }
#endif

bool NativeEditorAlive(uint64_t h) { return mehGUIEditor(h)!=nil; }
