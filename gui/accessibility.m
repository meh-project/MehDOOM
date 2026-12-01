// Accessibility objects use scalar IDs so retained system references cannot keep
// controls or GUI owners alive after shutdown.
@interface MehGUIAccessibility : NSAccessibilityElement {
@public
	uint64_t guiHandle, widgetID, parentID, editorID, flags;
	BOOL seen;
	NSString *role, *label, *value;
	NSRect frame;
}
@end
static NSString *mehAXRole(NSString *role)
{
	if ([role isEqualToString:@"button"]) { return NSAccessibilityButtonRole; }
	if ([role isEqualToString:@"checkbox"]) { return NSAccessibilityCheckBoxRole; }
	if ([role isEqualToString:@"radio"]) { return NSAccessibilityRadioButtonRole; }
	if ([role isEqualToString:@"radiogroup"]) { return NSAccessibilityRadioGroupRole; }
	if ([role isEqualToString:@"slider"]) { return NSAccessibilitySliderRole; }
	if ([role isEqualToString:@"progress"]) { return NSAccessibilityProgressIndicatorRole; }
	if ([role isEqualToString:@"list"]) { return NSAccessibilityListRole; }
	if ([role isEqualToString:@"row"]) { return NSAccessibilityRowRole; }
	if ([role isEqualToString:@"scrollarea"]) { return NSAccessibilityScrollAreaRole; }
	if ([role isEqualToString:@"scrollbar"]) { return NSAccessibilityScrollBarRole; }
	if ([role isEqualToString:@"text"]) { return NSAccessibilityStaticTextRole; }
	if ([role isEqualToString:@"image"]) { return NSAccessibilityImageRole; }
	if ([role isEqualToString:@"separator"]) { return NSAccessibilitySplitterRole; }
	return NSAccessibilityGroupRole;
}
@implementation MehGUIAccessibility
- (BOOL)isAccessibilityElement { MehGUIState *gui=mehGUI(guiHandle); return gui && [gui->accessibility objectForKey:mehNumber(widgetID)]==self; }
- (NSString *)accessibilityRole { return role; }
- (NSString *)accessibilityLabel { return label; }
- (id)accessibilityValue { if ([role isEqualToString:NSAccessibilityCheckBoxRole] || [role isEqualToString:NSAccessibilityRadioButtonRole]) { return mehNumber((flags&4)!=0); }; if ([role isEqualToString:NSAccessibilitySliderRole] || [role isEqualToString:NSAccessibilityScrollBarRole] || [role isEqualToString:NSAccessibilityProgressIndicatorRole]) { return [value length]?[(id)objc_getClass("NSNumber") numberWithDouble:[value doubleValue]]:nil; }; return value; }
- (NSRect)accessibilityFrame { return frame; }
- (BOOL)isAccessibilityEnabled { return [self isAccessibilityElement] && (flags&1)!=0; }
- (BOOL)isAccessibilityFocused { return [self isAccessibilityElement] && (flags&2)!=0; }
- (BOOL)isAccessibilitySelected { return [self isAccessibilityElement] && (flags&4)!=0; }
- (id)accessibilityParent { MehGUIState *gui=mehGUI(guiHandle); if (![self isAccessibilityElement]) { return nil; }; return parentID?[gui->accessibility objectForKey:mehNumber(parentID)]:mehGUIView(gui); }
- (NSArray *)accessibilityChildren
{
	MehGUIState *gui=mehGUI(guiHandle); NSMutableArray *children=mehClassMessage("NSMutableArray","array"); if (![self isAccessibilityElement]) { return children; }
	MehGUIEditor *editor=mehGUIEditor(editorID); if (editor && ![editor->proxy isHidden]) { [children addObject:editor->view]; }
	for (NSNumber *key in gui->accessibilityOrder) { MehGUIAccessibility *element=[gui->accessibility objectForKey:key]; if (element->parentID==widgetID) { [children addObject:element]; } }; return children;
}
- (NSArray *)accessibilitySelectedChildren { NSMutableArray *selected=mehClassMessage("NSMutableArray","array"); for (id child in [self accessibilityChildren]) { if ([child respondsToSelector:@selector(isAccessibilitySelected)] && [child isAccessibilitySelected]) { [selected addObject:child]; } }; return selected; }
- (void)setAccessibilityFocused:
(BOOL)focused { MehGUIState *gui=mehGUI(guiHandle); if ([self isAccessibilityElement] && focused && (flags&8) && (flags&1)) { [gui enqueue:2 widget:widgetID text:@"focus"]; } }
- (BOOL)perform:(NSString *)action { MehGUIState *gui=mehGUI(guiHandle); if (![self isAccessibilityElement] || !(flags&1)) { return NO; }; [gui enqueue:2 widget:widgetID text:action]; return YES; }
- (BOOL)accessibilityPerformPress { if (![role isEqualToString:NSAccessibilityButtonRole] && ![role isEqualToString:NSAccessibilityCheckBoxRole] && ![role isEqualToString:NSAccessibilityRadioButtonRole]) { return NO; }; return [self perform:@"press"]; }
- (BOOL)accessibilityPerformIncrement { if (![role isEqualToString:NSAccessibilitySliderRole] && ![role isEqualToString:NSAccessibilityScrollBarRole] && ![role isEqualToString:NSAccessibilityScrollAreaRole]) { return NO; }; return [self perform:@"increment"]; }
- (BOOL)accessibilityPerformDecrement { if (![role isEqualToString:NSAccessibilitySliderRole] && ![role isEqualToString:NSAccessibilityScrollBarRole] && ![role isEqualToString:NSAccessibilityScrollAreaRole]) { return NO; }; return [self perform:@"decrement"]; }
- (void)dealloc { [role release]; [label release]; [value release]; [super dealloc]; }
@end
@implementation MehCanvasView (MehGUIAccessibility)
- (BOOL)isAccessibilityElement { return NO; }
- (NSArray *)accessibilityChildren
{
	NSMutableArray *children=mehClassMessage("NSMutableArray","array");
	for (MehGUIState *gui in [mehGUIs allValues]) { if (mehGUIView(gui)!=self) { continue; }; for (NSNumber *key in gui->accessibilityOrder) { MehGUIAccessibility *element=[gui->accessibility objectForKey:key]; if (!element->parentID) { [children addObject:element]; } } }; return children;
}
@end
void guiAXBegin(uint64_t h)
{
	MehGUIState *gui=mehGUI(h); if (!gui) { return; }; for (MehGUIAccessibility *element in [gui->accessibility allValues]) { element->seen=NO; }; [gui->accessibilityOrder removeAllObjects];
}
char *guiAXUpdate(uint64_t h,uint64_t id,uint64_t parent,int64_t units,meh_list *geometry,char *role,char *label,char *value,uint64_t flags,uint64_t editorID)
{
	@autoreleasepool {
		if (@available(macOS 26.0,*)) {
			MehGUIState *gui=mehGUI(h); MehCanvasView *canvas=mehGUICanvas(gui); if (!canvas || !geometry || geometry->length!=4) { return "gui: invalid accessibility geometry"; }
			MehGUIAccessibility *element=[gui->accessibility objectForKey:mehNumber(id)]; if (!element) { element=[[mehClassMessage("MehGUIAccessibility","alloc") init] autorelease]; element->guiHandle=h; element->widgetID=id; [gui->accessibility setObject:element forKey:mehNumber(id)]; gui->accessibilityChanged=YES; }
			double *g=(double *)geometry->items; CGSize pixels=[canvas pixelSize]; MehCanvasLayout layout=[canvas layoutForWidth:pixels.width height:pixels.height]; double backing=[[canvas window] backingScaleFactor]; double scale=units==1?1:layout.pixelsPerUnit/backing;
			NSRect rect=NSMakeRect(g[0]*scale,g[1]*scale,g[2]*scale,g[3]*scale); if (units==0) { rect.origin.x+=layout.offsetX/backing; rect.origin.y+=layout.offsetY/backing; }
			NSString *semantic=mehAXRole(mehString(role)); MehGUIAccessibility *ancestor=[gui->accessibility objectForKey:mehNumber(parent)]; if (ancestor && [ancestor->role isEqualToString:NSAccessibilityListRole]) { semantic=NSAccessibilityRowRole; } NSRect frame=[[canvas window] convertRectToScreen:[canvas convertRect:rect toView:nil]];
			BOOL changed=element->flags!=flags || !NSEqualRects(element->frame,frame) || ![element->label isEqualToString:mehString(label)] || ![element->value isEqualToString:mehString(value)] || ![element->role isEqualToString:semantic];
			if (changed) { [element->role release]; element->role=[semantic copy]; [element->label release]; element->label=[mehString(label) copy]; [element->value release]; element->value=[mehString(value) copy]; gui->accessibilityChanged=YES; }
			element->seen=YES; element->parentID=parent; element->frame=frame; element->flags=flags; element->editorID=editorID; [gui->accessibilityOrder addObject:mehNumber(id)];
			MehGUIEditor *editor=mehGUIEditor(editorID); if (editor) { [editor->view setAccessibilityParent:element]; [editor->view setAccessibilityLabel:mehString(label)]; }
			return NULL;
		}
		return "gui: invalid accessibility geometry";
	}
}
void guiAXEnd(uint64_t h)
{
	@autoreleasepool { MehGUIState *gui=mehGUI(h); if (!gui) { return; }; NSArray *keys=[[gui->accessibility allKeys] copy]; for (NSNumber *key in keys) { MehGUIAccessibility *element=[gui->accessibility objectForKey:key]; if (!element->seen) { [gui->accessibility removeObjectForKey:key]; gui->accessibilityChanged=YES; } }; [keys release]; if (gui->accessibilityChanged) { NSAccessibilityPostNotification(mehGUIView(gui),NSAccessibilityLayoutChangedNotification); gui->accessibilityChanged=NO; } }
}
