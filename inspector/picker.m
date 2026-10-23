#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#include <string.h>
static char inspectorPath[4096];
static const char *inspectorSelectedPath(NSURL *url) {
	const char *path=url.path.UTF8String; if (!path || strlen(path)>=sizeof inspectorPath) return "";
	strcpy(inspectorPath,path); return inspectorPath;
}
const char *inspectorPickWAD(void) {
	@autoreleasepool {
		NSOpenPanel *panel=[(id)objc_getClass("NSOpenPanel") openPanel]; panel.title=@"Open WAD"; panel.canChooseDirectories=NO; panel.allowsMultipleSelection=NO;
		if ([panel runModal]!=NSModalResponseOK) return ""; return inspectorSelectedPath(panel.URL);
	}
}
const char *inspectorSavePath(const char *name) {
	@autoreleasepool {
		NSSavePanel *panel=[(id)objc_getClass("NSSavePanel") savePanel]; panel.title=@"Export WAD resource"; panel.nameFieldStringValue=[[[NSString alloc] initWithUTF8String:name] autorelease];
		if ([panel runModal]!=NSModalResponseOK) return ""; return inspectorSelectedPath(panel.URL);
	}
}
void inspectorMinimum(void) {
	for (NSWindow *window in NSApp.windows) { if (window.isVisible && ![window isKindOfClass:objc_getClass("NSPanel")]) { window.contentMinSize=NSMakeSize(880,600); break; } }
}
