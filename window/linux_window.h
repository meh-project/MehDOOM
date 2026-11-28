#ifndef MEHDOOM_LINUX_WINDOW_H
#define MEHDOOM_LINUX_WINDOW_H

#include <SDL3/SDL.h>
#include <cairo/cairo.h>
#include <stdint.h>

typedef struct LinuxTexture LinuxTexture;
typedef struct {
	SDL_Window *window;
	SDL_Renderer *renderer;
	SDL_Texture *screen;
	cairo_surface_t *front, *back, *snapshot;
	cairo_t *draw;
	LinuxTexture *textures;
	uint64_t handle, next_texture, wake_code;
	double next_frame, last_frame, wake_at, space_clip[4];
	int initial_width, initial_height, screen_width, screen_height;
	int resize_mode, space, saved_space;
	double saved_clip[4];
	bool frames, frame_after_input, quit, closed;
} LinuxWindow;

typedef struct {
	int width, height, points_w, points_h;
	double backing, scene_w, scene_h, scale, x, y;
} LinuxViewport;

LinuxWindow *linux_window(uint64_t handle);
LinuxViewport linux_viewport(LinuxWindow *window);
uint64_t linux_modifiers(SDL_Keymod mods);
void linux_wake(uint64_t code, double delay);
void linux_cancel_wake(uint64_t code);
char *linux_present(LinuxWindow *window);
void linux_canvas_close(LinuxWindow *window);
cairo_surface_t *linux_texture(LinuxWindow *window, uint64_t texture);
extern bool (*linux_editor_event)(const SDL_Event *event);

#endif
