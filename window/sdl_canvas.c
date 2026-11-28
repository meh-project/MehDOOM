// Included by sdl_window.c to use the generated Meh bridge.
struct SDLBackendTexture {
	SDLBackendTexture *next;
	cairo_surface_t *surface;
	uint64_t id;
};

static char *canvas_status(cairo_status_t status)
{
	return status == CAIRO_STATUS_SUCCESS ? NULL : (char *)cairo_status_to_string(status);
}

static cairo_t *drawing(uint64_t handle)
{
	SDLBackendWindow *w = sdl_window(handle);
	return w ? w->draw : NULL;
}

static bool finite_values(const double *values, size_t count)
{
	for (size_t i = 0; i < count; i++) if (!isfinite(values[i])) return false;
	return true;
}

static bool valid_colour(const double *values)
{
	for (int i = 0; i < 4; i++) if (!(values[i] >= 0 && values[i] <= 1)) return false;
	return true;
}

static const cairo_operator_t operators[] = {
	CAIRO_OPERATOR_OVER, CAIRO_OPERATOR_SOURCE, CAIRO_OPERATOR_ADD,
	CAIRO_OPERATOR_IN, CAIRO_OPERATOR_OUT, CAIRO_OPERATOR_ATOP,
	CAIRO_OPERATOR_DEST_OVER, CAIRO_OPERATOR_DEST_IN, CAIRO_OPERATOR_DEST_OUT,
	CAIRO_OPERATOR_DEST_ATOP, CAIRO_OPERATOR_XOR,
};

static bool valid_operator(int64_t mode)
{
	return mode >= 0 && mode < (int64_t)(sizeof operators / sizeof operators[0]);
}

char *canvasOpen(uint64_t handle)
{
	return sdl_window(handle) ? NULL : "canvas: invalid window";
}

void canvasSize(uint64_t handle, meh_ret_canvasSize *out)
{
	*out = (meh_ret_canvasSize){0};
	SDLBackendWindow *w = sdl_window(handle);
	if (!w) { out->f2 = "canvas: invalid window"; return; }
	SDLBackendViewport v = sdl_viewport(w);
	out->f0 = v.width;
	out->f1 = v.height;
}

void canvasPoints(uint64_t handle, meh_ret_canvasPoints *out)
{
	*out = (meh_ret_canvasPoints){0};
	SDLBackendWindow *w = sdl_window(handle);
	if (!w) { out->f3 = "canvas: invalid window"; return; }
	SDLBackendViewport v = sdl_viewport(w);
	out->f0 = v.points_w;
	out->f1 = v.points_h;
	out->f2 = v.backing;
}

void canvasLayout(uint64_t handle, meh_ret_canvasLayout *out)
{
	*out = (meh_ret_canvasLayout){0};
	SDLBackendWindow *w = sdl_window(handle);
	if (!w) { out->f5 = "canvas: invalid window"; return; }
	SDLBackendViewport v = sdl_viewport(w);
	out->f0 = v.scene_w;
	out->f1 = v.scene_h;
	out->f2 = v.scale;
	out->f3 = v.x;
	out->f4 = v.y;
}

char *canvasSetResizeMode(uint64_t handle, int64_t mode)
{
	SDLBackendWindow *w = sdl_window(handle);
	if (!w || (mode != 0 && mode != 1)) return "canvas: invalid resize mode or window";
	w->resize_mode = (int)mode;
	return NULL;
}

void canvasResizeMode(uint64_t handle, meh_ret_canvasResizeMode *out)
{
	*out = (meh_ret_canvasResizeMode){0};
	SDLBackendWindow *w = sdl_window(handle);
	if (!w) { out->f1 = "canvas: invalid window"; return; }
	out->f0 = w->resize_mode;
}

char *canvasSpace(uint64_t handle, int64_t space, double x, double y, double width, double height)
{
	SDLBackendWindow *w = sdl_window(handle);
	double clip[] = {x, y, width, height};
	if (!w || !w->draw || (space != 0 && space != 1) || !finite_values(clip, 4) ||
		(width < 0 && width != -1) || height < 0) return "canvas: invalid coordinate space or clip";
	SDLBackendViewport v = sdl_viewport(w);
	cairo_t *cr = w->draw;
	cairo_identity_matrix(cr);
	cairo_reset_clip(cr);
	if (space == 0) {
		cairo_translate(cr, v.x, v.y);
		cairo_scale(cr, v.scale, v.scale);
		cairo_rectangle(cr, 0, 0, v.scene_w, v.scene_h);
		cairo_clip(cr);
	} else {
		cairo_scale(cr, v.backing, v.backing);
	}
	if (width != -1) {
		cairo_rectangle(cr, x, y, width, height);
		cairo_clip(cr);
	}
	w->space = (int)space;
	memcpy(w->space_clip, clip, sizeof clip);
	return canvas_status(cairo_status(cr));
}

char *canvasBegin(uint64_t handle, double r, double g, double b, double a)
{
	SDLBackendWindow *w = sdl_window(handle);
	if (!w || w->snapshot || !valid_colour((double[]){r,g,b,a})) return "canvas: invalid frame or clear colour";
	SDLBackendViewport v = sdl_viewport(w);
	if (v.width <= 0 || v.height <= 0) return "canvas: window has no drawable area";
	if (w->draw) cairo_destroy(w->draw);
	if (w->back && (cairo_image_surface_get_width(w->back) != v.width ||
		cairo_image_surface_get_height(w->back) != v.height)) {
		cairo_surface_destroy(w->back);
		w->back = NULL;
	}
	if (!w->back) w->back = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, v.width, v.height);
	char *error = canvas_status(cairo_surface_status(w->back));
	if (error) {
		cairo_surface_destroy(w->back);
		w->back = NULL;
		w->draw = NULL;
		return error;
	}
	w->draw = cairo_create(w->back);
	cairo_set_operator(w->draw, CAIRO_OPERATOR_SOURCE);
	cairo_set_source_rgb(w->draw, 0, 0, 0);
	cairo_paint(w->draw);
	error = canvasSpace(handle, 0, 0, 0, -1, 0);
	cairo_set_source_rgba(w->draw, r, g, b, a);
	cairo_paint(w->draw);
	cairo_set_operator(w->draw, CAIRO_OPERATOR_OVER);
	return error;
}

char *canvasDraw(uint64_t handle, int64_t kind, double x, double y, double x2, double y2,
	double x3, double y3, double thickness, double r, double g, double b, double a)
{
	cairo_t *cr = drawing(handle);
	bool stroke = kind == 1 || kind == 3 || kind == 5 || kind == 7;
	if (!cr || !finite_values((double[]){x,y,x2,y2,x3,y3,thickness}, 7) ||
		!valid_colour((double[]){r,g,b,a}) || (stroke && thickness <= 0)) return "canvas: invalid draw command";
	cairo_new_path(cr);
	switch (kind) {
	case 1:
		cairo_move_to(cr, x, y);
		cairo_line_to(cr, x2, y2);
		break;
	case 2:
	case 3:
		if (x2 <= 0 || y2 <= 0) return "canvas: invalid rectangle";
		cairo_rectangle(cr, x, y, x2, y2);
		break;
	case 4:
	case 5:
		if (x2 <= 0) return "canvas: invalid circle";
		cairo_arc(cr, x, y, x2, 0, 6.283185307179586);
		break;
	case 6:
	case 7:
		cairo_move_to(cr, x, y);
		cairo_line_to(cr, x2, y2);
		cairo_line_to(cr, x3, y3);
		cairo_close_path(cr);
		break;
	default:
		return "canvas: unsupported primitive";
	}
	cairo_set_source_rgba(cr, r, g, b, a);
	if (stroke) {
		cairo_set_line_width(cr, thickness);
		cairo_stroke(cr);
	} else {
		cairo_fill(cr);
	}
	return canvas_status(cairo_status(cr));
}

char *sdl_present(SDLBackendWindow *w)
{
	if (SDL_GetWindowFlags(w->window) & SDL_WINDOW_MINIMIZED) return NULL;
	int width = cairo_image_surface_get_width(w->front);
	int height = cairo_image_surface_get_height(w->front);
	if (!w->screen || width != w->screen_width || height != w->screen_height) {
		SDL_DestroyTexture(w->screen);
		w->screen = SDL_CreateTexture(w->renderer, SDL_PIXELFORMAT_ARGB8888, SDL_TEXTUREACCESS_STREAMING, width, height);
		if (!w->screen) return (char *)SDL_GetError();
		SDL_SetTextureBlendMode(w->screen, SDL_BLENDMODE_NONE);
		w->screen_width = width;
		w->screen_height = height;
	}
	cairo_surface_flush(w->front);
	if (!SDL_UpdateTexture(w->screen, NULL, cairo_image_surface_get_data(w->front),
		cairo_image_surface_get_stride(w->front)) ||
		!SDL_RenderTexture(w->renderer, w->screen, NULL, NULL) ||
		!SDL_RenderPresent(w->renderer)) return (char *)SDL_GetError();
	return NULL;
}

char *canvasPresent(uint64_t handle)
{
	SDLBackendWindow *w = sdl_window(handle);
	if (!w || !w->draw || w->snapshot) return "canvas: Present requires an unstaged open frame";
	char *error = canvas_status(cairo_status(w->draw));
	cairo_destroy(w->draw);
	w->draw = NULL;
	if (error) return error;
	cairo_surface_t *previous = w->front;
	w->front = w->back;
	w->back = previous;
	return sdl_present(w);
}

static cairo_surface_t *copy_surface(cairo_surface_t *src, int x, int y, int width, int height)
{
	cairo_surface_t *copy = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, width, height);
	cairo_t *cr = cairo_create(copy);
	cairo_set_source_surface(cr, src, -x, -y);
	cairo_set_operator(cr, CAIRO_OPERATOR_SOURCE);
	cairo_paint(cr);
	cairo_destroy(cr);
	return copy;
}

char *canvasStage(uint64_t handle)
{
	SDLBackendWindow *w = sdl_window(handle);
	if (!w || !w->draw || w->snapshot) return "canvas: staging requires an unstaged open frame";
	w->snapshot = copy_surface(w->back, 0, 0,
		cairo_image_surface_get_width(w->back), cairo_image_surface_get_height(w->back));
	char *error = canvas_status(cairo_surface_status(w->snapshot));
	if (error) { cairo_surface_destroy(w->snapshot); w->snapshot = NULL; }
	w->saved_space = w->space;
	memcpy(w->saved_clip, w->space_clip, sizeof w->saved_clip);
	return error;
}

char *canvasFinishStage(uint64_t handle, bool commit)
{
	SDLBackendWindow *w = sdl_window(handle);
	if (!w || !w->snapshot) return "canvas: no staged frame";
	if (!commit) {
		cairo_save(w->draw);
		cairo_identity_matrix(w->draw);
		cairo_reset_clip(w->draw);
		cairo_set_source_surface(w->draw, w->snapshot, 0, 0);
		cairo_set_operator(w->draw, CAIRO_OPERATOR_SOURCE);
		cairo_paint(w->draw);
		cairo_restore(w->draw);
		canvasSpace(handle, w->saved_space, w->saved_clip[0], w->saved_clip[1], w->saved_clip[2], w->saved_clip[3]);
	}
	cairo_surface_destroy(w->snapshot);
	w->snapshot = NULL;
	return canvas_status(cairo_status(w->draw));
}

static uint64_t keep_texture(SDLBackendWindow *w, cairo_surface_t *surface)
{
	SDLBackendTexture *texture = cairo_surface_status(surface) == CAIRO_STATUS_SUCCESS ? malloc(sizeof *texture) : NULL;
	if (!texture) { cairo_surface_destroy(surface); return 0; }
	*texture = (SDLBackendTexture){.next = w->textures, .surface = surface, .id = ++w->next_texture};
	w->textures = texture;
	return texture->id;
}

cairo_surface_t *sdl_texture(SDLBackendWindow *w, uint64_t id)
{
	for (SDLBackendTexture *t = w ? w->textures : NULL; t; t = t->next) if (t->id == id) return t->surface;
	return NULL;
}

static char *update_pixels(cairo_surface_t *surface, const meh_list *pixels)
{
	int width = cairo_image_surface_get_width(surface);
	int height = cairo_image_surface_get_height(surface);
	if (!pixels || !pixels->items || pixels->length != (uint64_t)width * height * 4)
		return "canvas: expected width × height RGBA8 pixels";
	cairo_surface_flush(surface);
	unsigned char *dst = cairo_image_surface_get_data(surface);
	const uint8_t *src = (const uint8_t *)pixels->items;
	int stride = cairo_image_surface_get_stride(surface);
	for (int y = 0; y < height; y++) {
		uint32_t *row = (uint32_t *)(dst + (size_t)y * stride);
		for (int x = 0; x < width; x++, src += 4) {
			uint32_t a = src[3];
			row[x] = a << 24 | ((src[0] * a + 127) / 255) << 16 |
				((src[1] * a + 127) / 255) << 8 | ((src[2] * a + 127) / 255);
		}
	}
	cairo_surface_mark_dirty(surface);
	return NULL;
}

void canvasUpload(uint64_t handle, int64_t width, int64_t height, meh_list *pixels, meh_ret_canvasUpload *out)
{
	*out = (meh_ret_canvasUpload){0};
	SDLBackendWindow *w = sdl_window(handle);
	if (!w || width <= 0 || height <= 0 || width > 16384 || height > 16384) {
		out->f1 = "canvas: invalid texture dimensions or window";
		return;
	}
	cairo_surface_t *surface = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, (int)width, (int)height);
	out->f1 = canvas_status(cairo_surface_status(surface));
	if (!out->f1) out->f1 = update_pixels(surface, pixels);
	if (out->f1) { cairo_surface_destroy(surface); return; }
	out->f0 = keep_texture(w, surface);
	if (!out->f0) out->f1 = "canvas: could not allocate texture";
}

char *canvasUpdate(uint64_t h, uint64_t id, meh_list *pixels)
{
	cairo_surface_t *surface = sdl_texture(sdl_window(h), id);
	return surface ? update_pixels(surface, pixels) : "canvas: invalid texture";
}

void canvasTextureSize(uint64_t h, uint64_t id, meh_ret_canvasTextureSize *out)
{
	*out = (meh_ret_canvasTextureSize){0};
	cairo_surface_t *surface = sdl_texture(sdl_window(h), id);
	if (surface) {
		out->f0 = cairo_image_surface_get_width(surface);
		out->f1 = cairo_image_surface_get_height(surface);
	}
}

void canvasTextureClose(uint64_t h, uint64_t id)
{
	SDLBackendWindow *w = sdl_window(h);
	if (!w) return;
	SDLBackendTexture **link = &w->textures;
	while (*link && (*link)->id != id) link = &(*link)->next;
	if (*link) {
		SDLBackendTexture *t = *link;
		*link = t->next;
		cairo_surface_destroy(t->surface);
		free(t);
	}
}

static void paint_texture(cairo_t *cr, cairo_surface_t *surface, double width, double height,
	double sx, double sy, double sw, double sh, int sampling, double opacity)
{
	cairo_rectangle(cr, 0, 0, width, height);
	cairo_clip(cr);
	cairo_scale(cr, width / sw, height / sh);
	cairo_set_source_surface(cr, surface, -sx, -sy);
	cairo_pattern_set_extend(cairo_get_source(cr), CAIRO_EXTEND_PAD);
	cairo_pattern_set_filter(cairo_get_source(cr), sampling ? CAIRO_FILTER_NEAREST : CAIRO_FILTER_BILINEAR);
	cairo_paint_with_alpha(cr, opacity);
}

char *canvasSampledImage(uint64_t h, uint64_t id, double x, double y, double width, double height, int64_t sampling)
{
	cairo_t *cr = drawing(h);
	cairo_surface_t *surface = sdl_texture(sdl_window(h), id);
	if (!cr || !surface || !finite_values((double[]){x,y,width,height}, 4) ||
		width <= 0 || height <= 0 || (sampling != 0 && sampling != 1)) return "canvas: invalid image draw";
	cairo_save(cr);
	cairo_translate(cr, x, y);
	paint_texture(cr, surface, width, height, 0, 0,
		cairo_image_surface_get_width(surface), cairo_image_surface_get_height(surface), (int)sampling, 1);
	cairo_restore(cr);
	return canvas_status(cairo_status(cr));
}

char *canvasImage(uint64_t h, uint64_t id, double x, double y, double width, double height)
{
	return canvasSampledImage(h, id, x, y, width, height, 0);
}

uint64_t canvasCapture(uint64_t handle, int64_t units, double x, double y, double width, double height)
{
	SDLBackendWindow *w = sdl_window(handle);
	if (!w || !w->front || (units != 0 && units != 1) || !finite_values((double[]){x,y,width,height}, 4) ||
		width <= 0 || height <= 0) return 0;
	SDLBackendViewport v = sdl_viewport(w);
	double scale = units ? v.backing : v.scale;
	double ox = units ? 0 : v.x, oy = units ? 0 : v.y;
	int source_w = cairo_image_surface_get_width(w->front), source_h = cairo_image_surface_get_height(w->front);
	int left = (int)fmin(source_w, fmax(0, floor(x * scale + ox)));
	int top = (int)fmin(source_h, fmax(0, floor(y * scale + oy)));
	int right = (int)fmin(source_w, fmax(0, ceil((x + width) * scale + ox)));
	int bottom = (int)fmin(source_h, fmax(0, ceil((y + height) * scale + oy)));
	if (right <= left || bottom <= top) return 0;
	return keep_texture(w, copy_surface(w->front, left, top, right - left, bottom - top));
}

char *canvasGradient(uint64_t h, double x, double y, double width, double height, double ax, double ay,
	double dx, double dy, bool radial, meh_list *positions, meh_list *colours, int64_t mode)
{
	cairo_t *cr = drawing(h);
	if (!cr || !positions || !colours || !positions->items || !colours->items || !valid_operator(mode) ||
		!finite_values((double[]){x,y,width,height,ax,ay,dx,dy}, 8) || width <= 0 || height <= 0 ||
		(radial ? dx <= 0 || dy <= 0 : dx == 0 && dy == 0) || positions->length < 2 ||
		positions->length > 64 || colours->length != positions->length * 4) return "canvas: invalid gradient";
	const double *stops = (const double *)positions->items;
	const double *rgba = (const double *)colours->items;
	for (size_t i = 0; i < positions->length; i++) {
		if (!(stops[i] >= 0 && stops[i] <= 1) || (i && stops[i] < stops[i-1]) || !valid_colour(rgba + i*4))
			return "canvas: invalid gradient stops";
	}
	cairo_pattern_t *pattern = radial ? cairo_pattern_create_radial(0, 0, 0, 0, 0, 1) :
		cairo_pattern_create_linear(ax, ay, ax + dx, ay + dy);
	if (radial) {
		cairo_matrix_t matrix;
		cairo_matrix_init(&matrix, 1 / dx, 0, 0, 1 / dy, -ax / dx, -ay / dy);
		cairo_pattern_set_matrix(pattern, &matrix);
	}
	cairo_pattern_set_extend(pattern, CAIRO_EXTEND_PAD);
	for (size_t i = 0; i < positions->length; i++, rgba += 4)
		cairo_pattern_add_color_stop_rgba(pattern, stops[i], rgba[0], rgba[1], rgba[2], rgba[3]);
	cairo_save(cr);
	cairo_translate(cr, x, y);
	cairo_scale(cr, width, height);
	cairo_rectangle(cr, 0, 0, 1, 1);
	cairo_clip(cr);
	cairo_set_operator(cr, operators[mode]);
	cairo_set_source(cr, pattern);
	cairo_paint(cr);
	cairo_restore(cr);
	cairo_pattern_destroy(pattern);
	return canvas_status(cairo_status(cr));
}

static void tint_surface(cairo_surface_t *surface, const double *colour)
{
	cairo_surface_flush(surface);
	unsigned char *data = cairo_image_surface_get_data(surface);
	int width = cairo_image_surface_get_width(surface), height = cairo_image_surface_get_height(surface);
	int stride = cairo_image_surface_get_stride(surface);
	for (int y = 0; y < height; y++) {
		uint32_t *row = (uint32_t *)(data + (size_t)y * stride);
		for (int x = 0; x < width; x++) {
			uint32_t value = row[x];
			uint32_t r = (uint32_t)round(((value >> 16) & 255) * colour[0]);
			uint32_t g = (uint32_t)round(((value >> 8) & 255) * colour[1]);
			uint32_t b = (uint32_t)round((value & 255) * colour[2]);
			row[x] = (value & 0xff000000u) | r << 16 | g << 8 | b;
		}
	}
	cairo_surface_mark_dirty(surface);
}

static char *draw_sprites(uint64_t h, meh_list *textures, meh_list *geometry, meh_list *colours,
	meh_list *modes, int64_t count)
{
	SDLBackendWindow *w = sdl_window(h);
	if (!w || !w->draw || !textures || !geometry || count < 0 || count > INT_MAX / 12 ||
		(uint64_t)count > textures->length || (uint64_t)count * 12 > geometry->length ||
		(colours && (uint64_t)count * 4 > colours->length) || (modes && (uint64_t)count > modes->length))
		return "canvas: invalid sprite batch";
	const uint64_t *ids = (const uint64_t *)textures->items;
	const double *v = (const double *)geometry->items;
	const double *tint = colours ? (const double *)colours->items : NULL;
	const int64_t *blends = modes ? modes->items : NULL;
	for (int64_t i = 0; i < count; i++, v += 12) {
		cairo_surface_t *source = sdl_texture(w, ids[i]);
		const double *c = tint ? tint + i*4 : (double[]){1,1,1,1};
		int64_t mode = blends ? blends[i] : 0;
		if (!source || !finite_values(v, 12) || !valid_colour(c) || !valid_operator(mode) ||
			v[2] <= 0 || v[3] <= 0 || v[8] < 0 || v[9] < 0 || v[10] <= 0 || v[11] <= 0 ||
			v[8] + v[10] > 1.000001 || v[9] + v[11] > 1.000001) return "canvas: invalid sprite";
		int width = cairo_image_surface_get_width(source), height = cairo_image_surface_get_height(source);
		int sx = (int)round(v[8]*width), sy = (int)round(v[9]*height);
		int sw = (int)round(v[10]*width), sh = (int)round(v[11]*height);
		if (sw <= 0 || sh <= 0) return "canvas: empty sprite region";
		cairo_surface_t *region = cairo_surface_create_for_rectangle(source, sx, sy, sw, sh);
		if (c[0] != 1 || c[1] != 1 || c[2] != 1) {
			cairo_surface_destroy(region);
			region = copy_surface(source, sx, sy, sw, sh);
			if (cairo_surface_status(region) == CAIRO_STATUS_SUCCESS) tint_surface(region, c);
		}
		char *error = canvas_status(cairo_surface_status(region));
		if (!error) {
			cairo_save(w->draw);
			cairo_set_operator(w->draw, operators[mode]);
			cairo_translate(w->draw, v[0] + v[2]*v[4], v[1] + v[3]*v[5]);
			cairo_rotate(w->draw, atan2(v[6], v[7]));
			cairo_translate(w->draw, -v[2]*v[4], -v[3]*v[5]);
			paint_texture(w->draw, region, v[2], v[3], 0, 0, sw, sh, 0, c[3]);
			cairo_restore(w->draw);
		}
		cairo_surface_destroy(region);
		if (error) return error;
	}
	return canvas_status(cairo_status(w->draw));
}

char *canvasSprites(uint64_t h, meh_list *textures, meh_list *geometry, int64_t count)
{
	return draw_sprites(h, textures, geometry, NULL, NULL, count);
}

char *canvasStyledSprites(uint64_t h, meh_list *textures, meh_list *geometry, meh_list *colours, meh_list *modes, int64_t count)
{
	return draw_sprites(h, textures, geometry, colours, modes, count);
}

void sdl_canvas_close(SDLBackendWindow *w)
{
	if (w->draw) cairo_destroy(w->draw);
	if (w->front) cairo_surface_destroy(w->front);
	if (w->back) cairo_surface_destroy(w->back);
	if (w->snapshot) cairo_surface_destroy(w->snapshot);
	if (w->screen) SDL_DestroyTexture(w->screen);
	while (w->textures) canvasTextureClose(w->handle, w->textures->id);
}
