// Included by sdl_window.c.
typedef struct {
	char *text;
	cairo_text_extents_t extents;
} SDLBackendLine;

typedef struct {
	cairo_scaled_font_t *font;
	cairo_font_extents_t metrics;
	SDLBackendLine *lines;
	size_t count, capacity;
	double width, available;
	int alignment;
} SDLBackendText;

void textFontOpen(int64_t kind, char *name, double size, meh_ret_textFontOpen *out)
{
	*out = (meh_ret_textFontOpen){0};
	if ((kind != 0 && kind != 1) || !isfinite(size) || size <= 0 || size > 4096) {
		out->f1 = "text: expected a system font and a positive size";
		return;
	}
	bool heading = kind == 1 && strcmp(name, "Menlo-Bold") == 0;
	const char *family = kind == 0 ? "sans-serif" : heading ? "monospace" : name;
	cairo_font_face_t *face = cairo_toy_font_face_create(family,
		CAIRO_FONT_SLANT_NORMAL, heading ? CAIRO_FONT_WEIGHT_BOLD : CAIRO_FONT_WEIGHT_NORMAL);
	cairo_font_options_t *options = cairo_font_options_create();
	cairo_font_options_set_hint_metrics(options, CAIRO_HINT_METRICS_OFF);
	cairo_matrix_t font, device;
	cairo_matrix_init_scale(&font, size, size);
	cairo_matrix_init_identity(&device);
	cairo_scaled_font_t *scaled = cairo_scaled_font_create(face, &font, &device, options);
	cairo_font_options_destroy(options);
	cairo_font_face_destroy(face);
	out->f1 = canvas_status(cairo_scaled_font_status(scaled));
	if (out->f1) cairo_scaled_font_destroy(scaled);
	else out->f0 = (uintptr_t)scaled;
}

void textFontClose(uint64_t handle)
{
	if (handle) cairo_scaled_font_destroy((cairo_scaled_font_t *)(uintptr_t)handle);
}

void textLayoutClose(uint64_t handle)
{
	SDLBackendText *layout = (SDLBackendText *)(uintptr_t)handle;
	if (!layout) return;
	for (size_t i = 0; i < layout->count; i++) free(layout->lines[i].text);
	free(layout->lines);
	cairo_scaled_font_destroy(layout->font);
	free(layout);
}

static bool measure_line(SDLBackendText *layout, char *text, char *end, cairo_text_extents_t *metrics)
{
	char saved = *end;
	*end = '\0';
	cairo_scaled_font_text_extents(layout->font, text, metrics);
	*end = saved;
	return cairo_scaled_font_status(layout->font) == CAIRO_STATUS_SUCCESS;
}

static bool keep_line(SDLBackendText *layout, char *start, char *end)
{
	if (layout->count == layout->capacity) {
		size_t capacity = layout->capacity ? layout->capacity * 2 : 8;
		SDLBackendLine *lines = realloc(layout->lines, capacity * sizeof *lines);
		if (!lines) return false;
		layout->lines = lines;
		layout->capacity = capacity;
	}
	SDLBackendLine line;
	if (!measure_line(layout, start, end, &line.extents)) return false;
	line.text = strndup(start, (size_t)(end - start));
	if (!line.text) return false;
	layout->lines[layout->count++] = line;
	layout->width = fmax(layout->width, line.extents.x_advance);
	return true;
}

static bool wrap_paragraph(SDLBackendText *layout, char *start, char *end)
{
	if (layout->available <= 0 || start == end) return keep_line(layout, start, end);
	while (start < end) {
		char *at = start, *fit = start, *space = NULL;
		while (at < end) {
			if (*at == ' ' || *at == '\t') space = at;
			at++;
			while (at < end && ((unsigned char)*at & 0xc0) == 0x80) at++;
			cairo_text_extents_t metrics;
			if (!measure_line(layout, start, at, &metrics)) return false;
			if (metrics.x_advance > layout->available && fit != start) break;
			fit = at;
		}
		if (fit < end && space && space > start && space <= fit) fit = space;
		if (!keep_line(layout, start, fit)) return false;
		start = fit;
		while (start < end && (*start == ' ' || *start == '\t')) start++;
	}
	return true;
}

void textLayoutOpen(uint64_t font, char *text, double width, int64_t alignment, meh_ret_textLayoutOpen *out)
{
	*out = (meh_ret_textLayoutOpen){0};
	if (!font || !text || !isfinite(width) || width < 0 || alignment < 0 || alignment > 2) {
		out->f1 = "text: invalid layout";
		return;
	}
	SDLBackendText *layout = calloc(1, sizeof *layout);
	char *copy = strdup(text);
	if (!layout || !copy) {
		free(layout);
		free(copy);
		out->f1 = "text: could not allocate layout";
		return;
	}
	layout->font = cairo_scaled_font_reference((cairo_scaled_font_t *)(uintptr_t)font);
	cairo_scaled_font_extents(layout->font, &layout->metrics);
	layout->available = width;
	layout->alignment = (int)alignment;
	char *start = copy;
	for (;;) {
		char *newline = strchr(start, '\n');
		char *end = newline ? newline : start + strlen(start);
		if (end > start && end[-1] == '\r') end--;
		if (!wrap_paragraph(layout, start, end)) {
			out->f1 = "text: could not lay out text";
			textLayoutClose((uintptr_t)layout);
			break;
		}
		if (!newline) { out->f0 = (uintptr_t)layout; break; }
		start = newline + 1;
	}
	free(copy);
}

static double line_x(const SDLBackendText *layout, const SDLBackendLine *line)
{
	double width = layout->available > 0 ? layout->available : layout->width;
	double extra = fmax(0, width - line->extents.x_advance);
	return extra * layout->alignment / 2;
}

void textMetrics(uint64_t handle, meh_ret_textMetrics *out)
{
	*out = (meh_ret_textMetrics){0};
	SDLBackendText *layout = (SDLBackendText *)(uintptr_t)handle;
	if (!layout) return;
	out->f0 = layout->width;
	out->f1 = layout->metrics.height * layout->count;
	out->f6 = layout->metrics.ascent;
	out->f7 = layout->count;
	double left = INFINITY, top = INFINITY, right = -INFINITY, bottom = -INFINITY;
	for (size_t i = 0; i < layout->count; i++) {
		SDLBackendLine *line = layout->lines + i;
		if (line->extents.width <= 0 || line->extents.height <= 0) continue;
		double x = line_x(layout, line) + line->extents.x_bearing;
		double y = out->f6 + i * layout->metrics.height + line->extents.y_bearing;
		left = fmin(left, x);
		top = fmin(top, y);
		right = fmax(right, x + line->extents.width);
		bottom = fmax(bottom, y + line->extents.height);
	}
	if (isfinite(left)) {
		out->f2 = left;
		out->f3 = top;
		out->f4 = right - left;
		out->f5 = bottom - top;
	}
}

char *canvasTextStyle(uint64_t h, uint64_t id, double x, double y, double r, double g, double b, double a,
	int64_t mode, bool tint)
{
	cairo_t *cr = drawing(h);
	SDLBackendText *layout = (SDLBackendText *)(uintptr_t)id;
	if (!cr || !layout || !isfinite(x) || !isfinite(y) || !valid_colour((double[]){r,g,b,a}) ||
		!valid_operator(mode)) return "canvas: invalid text draw";
	cairo_save(cr);
	cairo_set_scaled_font(cr, layout->font);
	cairo_set_operator(cr, operators[mode]);
	cairo_set_source_rgba(cr, r, g, b, a);
	double baseline = y + layout->metrics.ascent;
	for (size_t i = 0; i < layout->count; i++, baseline += layout->metrics.height) {
		cairo_move_to(cr, x + line_x(layout, layout->lines + i), baseline);
		cairo_show_text(cr, layout->lines[i].text);
	}
	cairo_restore(cr);
	return canvas_status(cairo_status(cr));
}

char *canvasText(uint64_t h, uint64_t id, double x, double y, double r, double g, double b, double a)
{
	return canvasTextStyle(h, id, x, y, r, g, b, a, 0, false);
}
