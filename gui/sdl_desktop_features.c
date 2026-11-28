// Included by sdl_gui.c. SDL supplies native system cursors and clipboard
// access. Gooey's in-window drag path remains available with the SDL backend.
uint64_t guiCursorPreset(int64_t role)
{
	static const SDL_SystemCursor cursors[] = {
		SDL_SYSTEM_CURSOR_DEFAULT, SDL_SYSTEM_CURSOR_POINTER, SDL_SYSTEM_CURSOR_MOVE,
		SDL_SYSTEM_CURSOR_MOVE, SDL_SYSTEM_CURSOR_POINTER, SDL_SYSTEM_CURSOR_NOT_ALLOWED,
		SDL_SYSTEM_CURSOR_TEXT, SDL_SYSTEM_CURSOR_CROSSHAIR, SDL_SYSTEM_CURSOR_EW_RESIZE, SDL_SYSTEM_CURSOR_NS_RESIZE,
	};
	if (role < 0 || role >= (int64_t)(sizeof cursors / sizeof cursors[0])) return 0;
	return (uintptr_t)SDL_CreateSystemCursor(cursors[role]);
}

void guiCursorSet(uint64_t handle, uint64_t cursor)
{
	if (handle && handle == gui.handle) SDL_SetCursor(cursor ? (SDL_Cursor *)(uintptr_t)cursor : SDL_GetDefaultCursor());
}

void guiCursorClose(uint64_t cursor)
{
	if (cursor) SDL_DestroyCursor((SDL_Cursor *)(uintptr_t)cursor);
}

uint64_t guiCursorCreate(uint64_t canvas, meh_list *textures, meh_list *geometry, meh_list *durations,
	double width, double height, double hotspot_x, double hotspot_y)
{
	return 0;
}
char *guiCursorError(void) { return "gui: custom cursors are unavailable with the SDL backend"; }
void guiCursorSoftware(uint64_t handle, bool software) {}
void guiCursorPosition(uint64_t handle, double x, double y) {}

void guiAXBegin(uint64_t handle) {}
char *guiAXUpdate(uint64_t handle, uint64_t widget, uint64_t parent, int64_t units, meh_list *geometry,
	char *role, char *label, char *value, uint64_t flags, uint64_t editor) { return NULL; }
void guiAXEnd(uint64_t handle) {}

void guiDragRouter(uint64_t handle, meh_list *routers) {}
char *guiDragBegin(uint64_t handle, uint64_t widget, char *text, meh_list *files, int64_t operations, double time)
{ return NULL; }
bool guiDragActive(uint64_t handle) { return false; }
void guiDragCancel(uint64_t handle) {}
char *guiDragText(uint64_t handle) { return ""; }
int64_t guiDragFileCount(uint64_t handle) { return 0; }
char *guiDragFile(uint64_t handle, int64_t index) { return ""; }
bool guiDragLocal(uint64_t handle) { return false; }
double guiDragScene(uint64_t handle, double coordinate, int64_t axis)
{
	SDLBackendWindow *w = sdl_window(gui.canvas);
	if (!w || handle != gui.handle) return 0;
	SDLBackendViewport v = sdl_viewport(w);
	return v.scale > 0 ? (coordinate * v.backing - (axis ? v.y : v.x)) / v.scale : 0;
}
uint64_t guiDragModifiers(void) { return sdl_modifiers(SDL_GetModState()); }
void guiDragPreview(uint64_t handle, uint64_t texture, double width, double height, double x, double y) {}
