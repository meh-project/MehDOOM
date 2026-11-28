#ifndef MEHDOOM_SDL_WINDOW_H
#define MEHDOOM_SDL_WINDOW_H

#include <SDL3/SDL.h>
#include <cairo/cairo.h>
#include <stdint.h>

typedef struct SDLBackendTexture SDLBackendTexture;
typedef struct {
	SDL_Window *window;
	SDL_Renderer *renderer;
	SDL_Texture *screen;
	cairo_surface_t *front, *back, *snapshot;
	cairo_t *draw;
	SDLBackendTexture *textures;
	uint64_t handle, next_texture, wake_code;
	double next_frame, last_frame, wake_at, space_clip[4];
	int initial_width, initial_height, screen_width, screen_height;
	int resize_mode, space, saved_space;
	double saved_clip[4];
	bool frames, frame_after_input, quit, closed;
} SDLBackendWindow;

typedef struct {
	int width, height, points_w, points_h;
	double backing, scene_w, scene_h, scale, x, y;
} SDLBackendViewport;

SDLBackendWindow *sdl_window(uint64_t handle);
SDLBackendViewport sdl_viewport(SDLBackendWindow *window);
uint64_t sdl_modifiers(SDL_Keymod mods);
void sdl_wake(uint64_t code, double delay);
void sdl_cancel_wake(uint64_t code);
char *sdl_present(SDLBackendWindow *window);
void sdl_canvas_close(SDLBackendWindow *window);
cairo_surface_t *sdl_texture(SDLBackendWindow *window, uint64_t texture);
extern bool (*sdl_editor_event)(const SDL_Event *event);

#endif
