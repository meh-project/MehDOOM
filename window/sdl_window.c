#include "sdl_window.h"
#include "meh_bridge.h"

#include <limits.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>

static SDLBackendWindow desktop;
static uint64_t next_handle;
bool (*sdl_editor_event)(const SDL_Event *event);

SDLBackendWindow *sdl_window(uint64_t handle)
{
	return handle && handle == desktop.handle ? &desktop : NULL;
}

SDLBackendViewport sdl_viewport(SDLBackendWindow *w)
{
	SDLBackendViewport v = {0};
	SDL_GetWindowSize(w->window, &v.points_w, &v.points_h);
	SDL_GetRenderOutputSize(w->renderer, &v.width, &v.height);
	if (v.points_w <= 0) v.points_w = w->initial_width;
	if (v.points_h <= 0) v.points_h = w->initial_height;
	if (v.width <= 0) v.width = w->screen_width > 0 ? w->screen_width : v.points_w;
	if (v.height <= 0) v.height = w->screen_height > 0 ? w->screen_height : v.points_h;
	v.backing = v.points_w > 0 ? (double)v.width / v.points_w : 1;
	if (v.backing <= 0) v.backing = 1;
	double aspect = (double)w->initial_height / w->initial_width;
	if (w->resize_mode == 0) {
		v.scene_w = 1;
		v.scene_h = aspect;
		v.scale = fmin(v.width, v.height / aspect);
		v.x = (v.width - v.scale) / 2;
		v.y = (v.height - v.scale * aspect) / 2;
	} else {
		v.scale = w->initial_width * v.backing;
		v.scene_w = v.width / v.scale;
		v.scene_h = v.height / v.scale;
	}
	return v;
}

double MonotonicTime(void)
{
	return SDL_GetTicksNS() / 1e9;
}

void windowOpen(char *name, int64_t width, int64_t height, bool focus, meh_ret_windowOpen *out)
{
	*out = (meh_ret_windowOpen){0};
	if (desktop.handle || width <= 0 || height <= 0 || width > INT_MAX || height > INT_MAX) {
		out->f1 = "window: invalid dimensions or window already open";
		return;
	}
	if (!SDL_InitSubSystem(SDL_INIT_VIDEO)) {
		out->f1 = (char *)SDL_GetError();
		return;
	}
	SDL_WindowFlags flags = SDL_WINDOW_RESIZABLE | SDL_WINDOW_HIGH_PIXEL_DENSITY;
	desktop.window = SDL_CreateWindow(name, (int)width, (int)height, flags);
	if (desktop.window) desktop.renderer = SDL_CreateRenderer(desktop.window, NULL);
	if (!desktop.renderer) {
		static char message[512];
		SDL_snprintf(message, sizeof message, "window: %s", SDL_GetError());
		if (desktop.window) SDL_DestroyWindow(desktop.window);
		desktop = (SDLBackendWindow){0};
		SDL_QuitSubSystem(SDL_INIT_VIDEO);
		out->f1 = message;
		return;
	}
	desktop.handle = ++next_handle;
	desktop.initial_width = (int)width;
	desktop.initial_height = (int)height;
	if (focus) SDL_RaiseWindow(desktop.window);
	out->f0 = desktop.handle;
}

void windowClose(uint64_t handle)
{
	SDLBackendWindow *w = sdl_window(handle);
	if (!w) return;
	sdl_canvas_close(w);
	SDL_DestroyRenderer(w->renderer);
	SDL_DestroyWindow(w->window);
	*w = (SDLBackendWindow){0};
	SDL_QuitSubSystem(SDL_INIT_VIDEO);
}

char *windowMouseCapture(uint64_t handle, bool captured)
{
	SDLBackendWindow *w = sdl_window(handle);
	if (!w) return "window: invalid handle";
	return SDL_SetWindowRelativeMouseMode(w->window, captured) ? NULL : (char *)SDL_GetError();
}

bool windowMouseCaptured(uint64_t handle)
{
	SDLBackendWindow *w = sdl_window(handle);
	return w && SDL_GetWindowRelativeMouseMode(w->window);
}

bool windowFullscreen(uint64_t handle)
{
	SDLBackendWindow *w = sdl_window(handle);
	return w && (SDL_GetWindowFlags(w->window) & SDL_WINDOW_FULLSCREEN);
}

char *windowToggleFullscreen(uint64_t handle)
{
	SDLBackendWindow *w = sdl_window(handle);
	if (!w) return "window: invalid handle";
	return SDL_SetWindowFullscreen(w->window, !windowFullscreen(handle)) ? NULL : (char *)SDL_GetError();
}

void windowRequestQuit(uint64_t handle)
{
	SDLBackendWindow *w = sdl_window(handle);
	if (w) w->quit = true;
}

void windowResolveQuit(uint64_t handle, bool approve)
{
	SDLBackendWindow *w = sdl_window(handle);
	if (w && approve) w->closed = true;
}

char *windowStartFrames(uint64_t handle)
{
	SDLBackendWindow *w = sdl_window(handle);
	if (!w) return "window: invalid handle";
	if (!w->frames) {
		w->frames = true;
		w->last_frame = w->next_frame = MonotonicTime();
	}
	return NULL;
}

void windowStopFrames(uint64_t handle)
{
	SDLBackendWindow *w = sdl_window(handle);
	if (w) w->frames = false;
}

void sdl_wake(uint64_t code, double delay)
{
	double deadline = MonotonicTime() + fmax(0, delay);
	if (!desktop.wake_code || deadline < desktop.wake_at) {
		desktop.wake_at = deadline;
		desktop.wake_code = code;
	}
}

void sdl_cancel_wake(uint64_t code)
{
	if (desktop.wake_code == code) desktop.wake_code = 0;
}

uint64_t sdl_modifiers(SDL_Keymod mods)
{
	return (mods & SDL_KMOD_GUI ? 1048576u : 0) |
		(mods & SDL_KMOD_ALT ? 524288u : 0) |
		(mods & SDL_KMOD_CTRL ? 262144u : 0) |
		(mods & SDL_KMOD_SHIFT ? 131072u : 0);
}

// The shared input layer uses the original desktop key identifiers.
static const uint8_t key_codes[SDL_SCANCODE_COUNT] = {
	[SDL_SCANCODE_A]=0, [SDL_SCANCODE_B]=11, [SDL_SCANCODE_C]=8, [SDL_SCANCODE_D]=2, [SDL_SCANCODE_E]=14,
	[SDL_SCANCODE_F]=3, [SDL_SCANCODE_G]=5, [SDL_SCANCODE_H]=4, [SDL_SCANCODE_I]=34, [SDL_SCANCODE_J]=38,
	[SDL_SCANCODE_K]=40, [SDL_SCANCODE_L]=37, [SDL_SCANCODE_M]=46, [SDL_SCANCODE_N]=45, [SDL_SCANCODE_O]=31,
	[SDL_SCANCODE_P]=35, [SDL_SCANCODE_Q]=12, [SDL_SCANCODE_R]=15, [SDL_SCANCODE_S]=1, [SDL_SCANCODE_T]=17,
	[SDL_SCANCODE_U]=32, [SDL_SCANCODE_V]=9, [SDL_SCANCODE_W]=13, [SDL_SCANCODE_X]=7, [SDL_SCANCODE_Y]=16,
	[SDL_SCANCODE_Z]=6, [SDL_SCANCODE_1]=18, [SDL_SCANCODE_2]=19, [SDL_SCANCODE_3]=20, [SDL_SCANCODE_4]=21,
	[SDL_SCANCODE_5]=23, [SDL_SCANCODE_6]=22, [SDL_SCANCODE_7]=26, [SDL_SCANCODE_8]=28, [SDL_SCANCODE_9]=25,
	[SDL_SCANCODE_0]=29, [SDL_SCANCODE_MINUS]=27, [SDL_SCANCODE_EQUALS]=24, [SDL_SCANCODE_LEFTBRACKET]=33,
	[SDL_SCANCODE_RIGHTBRACKET]=30, [SDL_SCANCODE_SEMICOLON]=41, [SDL_SCANCODE_APOSTROPHE]=39,
	[SDL_SCANCODE_COMMA]=43, [SDL_SCANCODE_PERIOD]=47, [SDL_SCANCODE_SLASH]=44, [SDL_SCANCODE_BACKSLASH]=42,
	[SDL_SCANCODE_GRAVE]=50, [SDL_SCANCODE_RETURN]=36, [SDL_SCANCODE_KP_ENTER]=76, [SDL_SCANCODE_TAB]=48,
	[SDL_SCANCODE_SPACE]=49, [SDL_SCANCODE_BACKSPACE]=51, [SDL_SCANCODE_DELETE]=117, [SDL_SCANCODE_ESCAPE]=53,
	[SDL_SCANCODE_F1]=122, [SDL_SCANCODE_F2]=120, [SDL_SCANCODE_F3]=99, [SDL_SCANCODE_F4]=118,
	[SDL_SCANCODE_F5]=96, [SDL_SCANCODE_F6]=97, [SDL_SCANCODE_F7]=98, [SDL_SCANCODE_F8]=100,
	[SDL_SCANCODE_F9]=101, [SDL_SCANCODE_F10]=109, [SDL_SCANCODE_F11]=103, [SDL_SCANCODE_F12]=111,
	[SDL_SCANCODE_HOME]=115, [SDL_SCANCODE_END]=119, [SDL_SCANCODE_PAGEUP]=116, [SDL_SCANCODE_PAGEDOWN]=121,
	[SDL_SCANCODE_LEFT]=123, [SDL_SCANCODE_RIGHT]=124, [SDL_SCANCODE_DOWN]=125, [SDL_SCANCODE_UP]=126,
	[SDL_SCANCODE_PAUSE]=113, [SDL_SCANCODE_KP_PLUS]=69, [SDL_SCANCODE_KP_MINUS]=78,
};

static void pointer(SDLBackendWindow *w, meh_ret_windowNext *out, double x, double y)
{
	SDLBackendViewport v = sdl_viewport(w);
	out->f8 = x;
	out->f9 = y;
	if (v.scale > 0) {
		out->f1 = (x * v.backing - v.x) / v.scale;
		out->f2 = (y * v.backing - v.y) / v.scale;
	}
}

static void dispatch(SDLBackendWindow *w, const SDL_Event *event, meh_ret_windowNext *out)
{
	out->f5 = event->common.timestamp / 1e9;
	out->f4 = sdl_modifiers(SDL_GetModState());
	if (sdl_editor_event && sdl_editor_event(event)) return;
	switch (event->type) {
	case SDL_EVENT_QUIT:
	case SDL_EVENT_WINDOW_CLOSE_REQUESTED:
		w->quit = true;
		break;
	case SDL_EVENT_RENDER_DEVICE_RESET:
		SDL_DestroyTexture(w->screen);
		w->screen = NULL;
		// Recreate the presentation texture from the retained CPU surface.
		/* fall through */
	case SDL_EVENT_WINDOW_PIXEL_SIZE_CHANGED:
	case SDL_EVENT_WINDOW_EXPOSED:
	case SDL_EVENT_WINDOW_RESTORED:
		if (w->front) sdl_present(w);
		out->f0 = 12;
		break;
	case SDL_EVENT_WINDOW_FOCUS_GAINED:
	case SDL_EVENT_WINDOW_FOCUS_LOST:
		out->f0 = 13;
		out->f3 = event->type == SDL_EVENT_WINDOW_FOCUS_GAINED;
		if (!out->f3) windowMouseCapture(w->handle, false);
		break;
	case SDL_EVENT_KEY_DOWN:
	case SDL_EVENT_KEY_UP: {
		SDL_Scancode scan = event->key.scancode;
		if (event->key.down && event->key.key == SDLK_Q && (event->key.mod & SDL_KMOD_CTRL)) {
			if (!event->key.repeat) w->quit = true;
			break;
		}
		if (scan >= SDL_SCANCODE_LCTRL && scan <= SDL_SCANCODE_RGUI) out->f0 = 15;
		else out->f0 = event->key.down ? 4 : 5;
		uint8_t key = scan < SDL_SCANCODE_COUNT ? key_codes[scan] : 0;
		out->f3 = key || scan == SDL_SCANCODE_A ? key : 255;
		out->f4 = sdl_modifiers(event->key.mod);
		out->f13 = event->key.repeat;
		break;
	}
	case SDL_EVENT_MOUSE_MOTION:
		out->f0 = windowMouseCaptured(w->handle) ? 16 : 1;
		pointer(w, out, event->motion.x, event->motion.y);
		out->f14 = event->motion.xrel;
		out->f15 = event->motion.yrel;
		break;
	case SDL_EVENT_MOUSE_BUTTON_DOWN:
	case SDL_EVENT_MOUSE_BUTTON_UP:
		out->f0 = event->button.down ? 2 : 3;
		out->f3 = event->button.button == SDL_BUTTON_RIGHT ? 1 :
			event->button.button == SDL_BUTTON_MIDDLE ? 2 : event->button.button - 1;
		out->f12 = event->button.clicks;
		pointer(w, out, event->button.x, event->button.y);
		break;
	case SDL_EVENT_MOUSE_WHEEL: {
		double direction = event->wheel.direction == SDL_MOUSEWHEEL_FLIPPED ? -1 : 1;
		out->f0 = 11;
		out->f10 = direction * event->wheel.x;
		out->f11 = direction * event->wheel.y;
		pointer(w, out, event->wheel.mouse_x, event->wheel.mouse_y);
		break;
	}
	default:
		break;
	}
}

void windowNext(uint64_t handle, double deadline, meh_ret_windowNext *out)
{
	SDLBackendWindow *w = sdl_window(handle);
	for (;;) {
		*out = (meh_ret_windowNext){0};
		if (!w || w->closed) { out->f0 = 6; return; }
		if (w->quit) { w->quit = false; out->f0 = 8; return; }
		double now = MonotonicTime();
		SDL_Event event;
		bool ready = w->frames && now >= w->next_frame;
		if ((!ready || !w->frame_after_input) && SDL_PollEvent(&event)) {
			dispatch(w, &event, out);
			w->frame_after_input = true;
			if (out->f0) return;
			continue;
		}
		if (ready) {
			const SDL_DisplayMode *mode = SDL_GetCurrentDisplayMode(SDL_GetDisplayForWindow(w->window));
			double period = 1.0 / (mode && mode->refresh_rate > 0 ? mode->refresh_rate : 60);
			w->next_frame = now + period;
			out->f0 = 9;
			out->f5 = now;
			out->f6 = now - w->last_frame;
			out->f7 = w->next_frame;
			w->last_frame = now;
			w->frame_after_input = false;
			return;
		}
		if (w->wake_code && now >= w->wake_at) {
			out->f0 = 14;
			out->f3 = w->wake_code;
			w->wake_code = 0;
			return;
		}
		if (deadline == -2 || (deadline >= 0 && now >= deadline)) { out->f0 = 10; return; }
		double until = deadline >= 0 ? deadline : INFINITY;
		if (w->frames) until = fmin(until, w->next_frame);
		if (w->wake_code) until = fmin(until, w->wake_at);
		int timeout = isinf(until) ? -1 : (int)fmin(INT_MAX, ceil(fmax(0, until - now) * 1000));
		if (SDL_WaitEventTimeout(&event, timeout)) {
			dispatch(w, &event, out);
			w->frame_after_input = true;
			if (out->f0) return;
		}
	}
}

void windowAddMenu(uint64_t handle, uint64_t parent, char *title, meh_ret_windowAddMenu *out)
{
	*out = (meh_ret_windowAddMenu){.f1 = "window: native menu bars are unavailable with the SDL backend"};
}

char *windowAddItem(uint64_t h, uint64_t menu, uint64_t id, char *title, char *key, uint64_t mods)
{ return "window: native menu bars are unavailable with the SDL backend"; }
char *windowAddSeparator(uint64_t h, uint64_t menu)
{ return "window: native menu bars are unavailable with the SDL backend"; }
char *windowSetItemChecked(uint64_t h, uint64_t menu, uint64_t id, bool checked)
{ return "window: native menu bars are unavailable with the SDL backend"; }

typedef struct {
	SDL_Semaphore *done;
	char *path;
} Picker;

static void SDLCALL picked(void *user, const char *const *files, int filter)
{
	Picker *picker = user;
	if (files && files[0]) picker->path = SDL_strdup(files[0]);
	SDL_SignalSemaphore(picker->done);
}

static char *pick_path(int kind, const char *name)
{
	static char *selected;
	SDL_free(selected);
	selected = NULL;
	if (!desktop.window) return "";
	Picker picker = {.done = SDL_CreateSemaphore(0)};
	if (!picker.done) return "";
	if (kind == 0) SDL_ShowOpenFolderDialog(picked, &picker, desktop.window, NULL, false);
	if (kind == 1) SDL_ShowOpenFileDialog(picked, &picker, desktop.window, NULL, 0, NULL, false);
	if (kind == 2) SDL_ShowSaveFileDialog(picked, &picker, desktop.window, NULL, 0, name);
	while (!SDL_WaitSemaphoreTimeout(picker.done, 10)) SDL_PumpEvents();
	SDL_DestroySemaphore(picker.done);
	selected = picker.path;
	return selected ? selected : "";
}

char *doomPickFolder(void) { return pick_path(0, NULL); }
char *inspectorPickWAD(void) { return pick_path(1, NULL); }
char *inspectorSavePath(char *name) { return pick_path(2, name); }
void doomGalleryMinimum(void) { if (desktop.window) SDL_SetWindowMinimumSize(desktop.window, 360, 320); }
void inspectorMinimum(void) { if (desktop.window) SDL_SetWindowMinimumSize(desktop.window, 880, 600); }

#include "sdl_canvas.c"
#include "sdl_text.c"
