#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#include <string.h>

const char *doomPickFolder(void) {
	static char selected[4096];
	selected[0] = 0;
	@autoreleasepool {
		if (![NSThread isMainThread]) return "";
		NSOpenPanel *panel = [(id)objc_getClass("NSOpenPanel") openPanel];
		panel.title = @"Choose your DOOM WAD folder";
		panel.canChooseFiles = NO;
		panel.canChooseDirectories = YES;
		panel.allowsMultipleSelection = NO;
		if ([panel runModal] != NSModalResponseOK) return "";
		const char *path = panel.URL.path.UTF8String;
		if (path && strlen(path) < sizeof selected) strcpy(selected, path);
	}
	return selected;
}

void doomGalleryMinimum(void) {
	for (NSWindow *window in NSApp.windows) {
		if (window.isVisible && ![window isKindOfClass:objc_getClass("NSPanel")]) {
			window.contentMinSize = NSMakeSize(360, 320);
			break;
		}
	}
}
