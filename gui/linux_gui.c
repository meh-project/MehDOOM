#include "../window/linux_window.h"
#include "meh_bridge.h"

#include <math.h>
#include <stdlib.h>
#include <string.h>

enum { Multiline = 1, ReadOnly = 4, Enabled = 8, Visible = 16 };

typedef struct Editor {
	struct Editor *next;
	uint64_t id, widget, flags, changes;
	char *text, *placeholder, *undo, *redo;
	size_t cursor, anchor;
	double box[4], colour[4], size, scroll_x, scroll_y;
	bool selecting, pending;
} Editor;

static struct {
	uint64_t handle, canvas, widget, next_editor;
	Editor *editors, *focused;
} gui;
static uint64_t next_gui;

static char *gui_error = "gui: could not create a Linux editor";

static Editor *find_editor(uint64_t id)
{
	for (Editor *e = gui.editors; e; e = e->next) if (e->id == id) return e;
	return NULL;
}

static void changed(Editor *e, uint64_t flags)
{
	e->changes |= flags;
	e->pending = true;
	linux_wake(gui.handle, 0);
}

static void range(Editor *e, size_t *start, size_t *end)
{
	*start = e->anchor < e->cursor ? e->anchor : e->cursor;
	*end = e->anchor > e->cursor ? e->anchor : e->cursor;
}

static size_t utf8_next(const char *text, size_t at)
{
	if (!text[at]) return at;
	do { at++; } while (((unsigned char)text[at] & 0xc0) == 0x80);
	return at;
}

static size_t utf8_previous(const char *text, size_t at)
{
	if (!at) return 0;
	do { at--; } while (at && ((unsigned char)text[at] & 0xc0) == 0x80);
	return at;
}

static bool replace_selection(Editor *e, const char *insert)
{
	if (e->flags & ReadOnly) return false;
	size_t start, end;
	range(e, &start, &end);
	size_t remaining = strlen(e->text + end);
	size_t length = e->flags & Multiline ? strlen(insert) : strcspn(insert, "\r\n");
	if (!length && start == end) return false;
	if (start + remaining + length > 1024 * 1024) return false;
	char *text = malloc(start + length + remaining + 1);
	if (!text) return false;
	memcpy(text, e->text, start);
	memcpy(text + start, insert, length);
	memcpy(text + start + length, e->text + end, remaining + 1);
	free(e->undo);
	free(e->redo);
	e->undo = e->text;
	e->redo = NULL;
	e->text = text;
	e->cursor = e->anchor = start + length;
	changed(e, 1);
	return true;
}

static bool edit_command(Editor *e, int64_t command)
{
	if (!e) return false;
	size_t start, end;
	range(e, &start, &end);
	switch (command) {
	case 1:
		e->anchor = 0;
		e->cursor = strlen(e->text);
		return true;
	case 2:
	case 3: {
		if (start == end || (command == 3 && (e->flags & ReadOnly))) return false;
		char saved = e->text[end];
		e->text[end] = '\0';
		bool copied = SDL_SetClipboardText(e->text + start);
		e->text[end] = saved;
		return copied && (command == 2 || replace_selection(e, ""));
	}
	case 4: {
		char *text = SDL_GetClipboardText();
		bool pasted = text && *text && replace_selection(e, text);
		SDL_free(text);
		return pasted;
	}
	case 5:
	case 6: {
		char **from = command == 5 ? &e->undo : &e->redo;
		char **to = command == 5 ? &e->redo : &e->undo;
		if (!*from || (e->flags & ReadOnly)) return false;
		free(*to);
		*to = e->text;
		e->text = *from;
		*from = NULL;
		e->cursor = e->anchor = strlen(e->text);
		changed(e, 1);
		return true;
	}
	default:
		return false;
	}
}

static size_t start_of_line(const char *text, size_t at)
{
	while (at && text[at-1] != '\n') at--;
	return at;
}

static size_t end_of_line(const char *text, size_t at)
{
	return at + strcspn(text + at, "\n");
}

static bool editor_event(const SDL_Event *event)
{
	Editor *e = gui.focused;
	if (!e || (e->flags & (Enabled | Visible)) != (Enabled | Visible)) return false;
	if (event->type == SDL_EVENT_TEXT_INPUT) {
		replace_selection(e, event->text.text);
		return true;
	}
	if (event->type != SDL_EVENT_KEY_DOWN) return false;
	SDL_Keycode key = event->key.key;
	SDL_Keymod mods = event->key.mod;
	if (mods & (SDL_KMOD_CTRL | SDL_KMOD_GUI)) {
		int command = key == SDLK_A ? 1 : key == SDLK_C ? 2 : key == SDLK_X ? 3 :
			key == SDLK_V ? 4 : key == SDLK_Z ? (mods & SDL_KMOD_SHIFT ? 6 : 5) : key == SDLK_Y ? 6 : 0;
		if (!command) return false;
		if (edit_command(e, command)) linux_wake(gui.handle, 0);
		return true;
	}
	if (key == SDLK_RETURN || key == SDLK_KP_ENTER) {
		if (e->flags & Multiline) replace_selection(e, "\n");
		else changed(e, 2);
		return true;
	}
	if (key == SDLK_BACKSPACE || key == SDLK_DELETE) {
		if (e->flags & ReadOnly) return true;
		if (e->cursor == e->anchor)
			e->anchor = key == SDLK_BACKSPACE ? utf8_previous(e->text, e->cursor) : utf8_next(e->text, e->cursor);
		replace_selection(e, "");
		return true;
	}
	size_t at = e->cursor, start, end;
	range(e, &start, &end);
	bool extend = (mods & SDL_KMOD_SHIFT) != 0;
	switch (key) {
	case SDLK_LEFT: at = !extend && start < end ? start : utf8_previous(e->text, at); break;
	case SDLK_RIGHT: at = !extend && start < end ? end : utf8_next(e->text, at); break;
	case SDLK_HOME: at = start_of_line(e->text, at); break;
	case SDLK_END: at = end_of_line(e->text, at); break;
	case SDLK_UP:
	case SDLK_DOWN: {
		size_t line = start_of_line(e->text, at), finish = end_of_line(e->text, at);
		if (key == SDLK_UP && line) at = start_of_line(e->text, line - 1);
		else if (key == SDLK_DOWN && e->text[finish]) at = finish + 1;
		else break;
		for (size_t column = line; column < e->cursor && e->text[at] && e->text[at] != '\n'; ) {
			at = utf8_next(e->text, at);
			column = utf8_next(e->text, column);
		}
		break;
	}
	default: return false;
	}
	e->cursor = at;
	if (!extend) e->anchor = at;
	linux_wake(gui.handle, 0);
	return true;
}

uint64_t guiNativeOpen(uint64_t canvas)
{
	if (gui.handle || !linux_window(canvas)) return 0;
	gui.canvas = canvas;
	gui.handle = ++next_gui;
	linux_editor_event = editor_event;
	return gui.handle;
}

char *guiNativeError(void) { return gui_error; }

bool guiEditorAlive(uint64_t editor) { return find_editor(editor) != NULL; }

static void set_focus(Editor *editor)
{
	LinuxWindow *w = linux_window(gui.canvas);
	gui.focused = editor;
	if (!w) return;
	if (editor && !(editor->flags & ReadOnly)) SDL_StartTextInput(w->window);
	else SDL_StopTextInput(w->window);
}

void guiEditorClose(uint64_t editor)
{
	Editor **link = &gui.editors;
	while (*link && (*link)->id != editor) link = &(*link)->next;
	if (!*link) return;
	Editor *e = *link;
	if (gui.focused == e) set_focus(NULL);
	*link = e->next;
	free(e->text);
	free(e->placeholder);
	free(e->undo);
	free(e->redo);
	free(e);
}

void guiNativeClose(uint64_t handle)
{
	if (!handle || handle != gui.handle) return;
	while (gui.editors) guiEditorClose(gui.editors->id);
	linux_cancel_wake(gui.handle);
	linux_editor_event = NULL;
	gui.handle = gui.canvas = gui.widget = 0;
}

void guiNativeWake(uint64_t handle, double delay) { if (handle && handle == gui.handle) linux_wake(handle, delay); }
bool guiNativeVisible(uint64_t handle)
{
	LinuxWindow *w = linux_window(gui.canvas);
	return handle && handle == gui.handle && w &&
		!(SDL_GetWindowFlags(w->window) & (SDL_WINDOW_HIDDEN | SDL_WINDOW_MINIMIZED));
}
int64_t guiNativeNext(uint64_t handle)
{
	if (handle && handle == gui.handle) {
		for (Editor *e = gui.editors; e; e = e->next) {
			if (e->pending) { e->pending = false; gui.widget = e->widget; return 1; }
		}
	}
	return 0;
}
uint64_t guiNativeWidget(uint64_t handle) { return handle == gui.handle ? gui.widget : 0; }
char *guiNativeText(uint64_t handle) { return ""; }

uint64_t guiEditorOpen(uint64_t handle, uint64_t widget, char *text)
{
	if (!handle || handle != gui.handle) return 0;
	Editor *e = calloc(1, sizeof *e);
	if (!e) return 0;
	e->text = strdup(text);
	if (!e->text) { free(e); return 0; }
	e->id = ++gui.next_editor;
	e->widget = widget;
	e->next = gui.editors;
	gui.editors = e;
	return e->id;
}

char *guiEditorConfigure(uint64_t editor, int64_t units, meh_list *geometry, double size,
	meh_list *colour, uint64_t flags, char *placeholder)
{
	Editor *e = find_editor(editor);
	if (!e || !geometry || geometry->length != 8 || !colour || colour->length != 4 ||
		!isfinite(size) || size <= 0) return "gui: invalid editor configuration";
	if (!e->placeholder || strcmp(e->placeholder, placeholder)) {
		char *copy = strdup(placeholder);
		if (!copy) return gui_error;
		free(e->placeholder);
		e->placeholder = copy;
	}
	memcpy(e->box, geometry->items, sizeof e->box);
	memcpy(e->colour, colour->items, sizeof e->colour);
	e->size = size;
	bool update_focus = gui.focused == e && ((e->flags ^ flags) & ReadOnly);
	e->flags = flags;
	if (gui.focused == e && (flags & (Enabled | Visible)) != (Enabled | Visible)) set_focus(NULL);
	else if (update_focus) set_focus(e);
	return NULL;
}

char *guiEditorSetText(uint64_t editor, char *text)
{
	Editor *e = find_editor(editor);
	if (!e) return gui_error;
	if (!strcmp(e->text, text)) return NULL;
	char *copy = strdup(text);
	if (!copy) return gui_error;
	free(e->text);
	free(e->undo);
	free(e->redo);
	e->text = copy;
	e->undo = e->redo = NULL;
	e->cursor = e->anchor = 0;
	e->scroll_x = e->scroll_y = 0;
	return NULL;
}

char *guiEditorText(uint64_t editor)
{
	Editor *e = find_editor(editor);
	return e ? e->text : "";
}
uint64_t guiEditorFlags(uint64_t editor)
{
	Editor *e = find_editor(editor);
	if (!e) return 0;
	uint64_t changes = e->changes;
	e->changes = 0;
	return changes;
}
void guiEditorFocus(uint64_t editor, bool focus)
{
	Editor *e = find_editor(editor);
	if (e && (focus || gui.focused == e)) set_focus(focus ? e : NULL);
}
void guiEditorCancel(uint64_t editor) { Editor *e = find_editor(editor); if (e) e->selecting = false; }
void guiEditorReset(uint64_t editor)
{
	Editor *e = find_editor(editor);
	if (!e) return;
	e->selecting = false;
	e->cursor = e->anchor = 0;
	e->scroll_x = e->scroll_y = 0;
}
void guiEditorHide(uint64_t editor)
{
	Editor *e = find_editor(editor);
	if (!e) return;
	e->flags &= ~Visible;
	if (gui.focused == e) set_focus(NULL);
}
bool guiEditorCommand(uint64_t editor, int64_t command) { return edit_command(find_editor(editor), command); }

static bool selection_index(const char *text, int64_t index, size_t *offset)
{
	if (index < 0) return false;
	size_t at = 0;
	while (index && text[at]) {
		index -= (unsigned char)text[at] >= 0xf0 ? 2 : 1;
		at = utf8_next(text, at);
	}
	*offset = at;
	return index == 0;
}

char *guiEditorSelect(uint64_t editor, int64_t start, int64_t length)
{
	Editor *e = find_editor(editor);
	size_t left, right;
	if (!e || start < 0 || length < 0 || start > INT64_MAX - length ||
		!selection_index(e->text, start, &left) || !selection_index(e->text, start + length, &right))
		return "gui: invalid editor selection";
	e->anchor = left;
	e->cursor = right;
	return NULL;
}

int64_t guiEditorSelection(uint64_t editor, int64_t index)
{
	Editor *e = find_editor(editor);
	if (!e) return 0;
	size_t start, end;
	range(e, &start, &end);
	int64_t units = 0;
	for (size_t at = 0, limit = index ? end : start; at < limit; at = utf8_next(e->text, at))
		units += (unsigned char)e->text[at] >= 0xf0 ? 2 : 1;
	return units;
}

static void editor_font(cairo_t *cr, Editor *e, cairo_font_extents_t *font)
{
	cairo_select_font_face(cr, "sans-serif", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_NORMAL);
	cairo_set_font_size(cr, e->size);
	cairo_font_extents(cr, font);
	font->height = fmax(font->height, e->size);
}

static double advance(cairo_t *cr, char *text, size_t start, size_t end)
{
	char saved = text[end];
	text[end] = '\0';
	cairo_text_extents_t extents;
	cairo_text_extents(cr, text + start, &extents);
	text[end] = saved;
	return extents.x_advance;
}

static size_t line_count(const char *text, size_t end)
{
	size_t count = 0;
	for (size_t at = 0; at < end; at++) if (text[at] == '\n') count++;
	return count;
}

static void caret(cairo_t *cr, Editor *e, const cairo_font_extents_t *font, double *x, double *y)
{
	*x = advance(cr, e->text, start_of_line(e->text, e->cursor), e->cursor);
	*y = line_count(e->text, e->cursor) * font->height;
}

static cairo_t *measure_editor(Editor *e, cairo_font_extents_t *font)
{
	cairo_surface_t *surface = cairo_recording_surface_create(CAIRO_CONTENT_COLOR_ALPHA, NULL);
	cairo_t *cr = cairo_create(surface);
	cairo_surface_destroy(surface);
	editor_font(cr, e, font);
	return cr;
}

double guiEditorCaret(uint64_t editor, int64_t index)
{
	Editor *e = find_editor(editor);
	if (!e || gui.focused != e || (e->flags & ReadOnly)) return 0;
	if (index == 4) return 1;
	cairo_font_extents_t font;
	cairo_t *cr = measure_editor(e, &font);
	double x, y;
	caret(cr, e, &font, &x, &y);
	cairo_destroy(cr);
	double values[] = {x - e->scroll_x, y - e->scroll_y, e->size / 12, font.height};
	return index >= 0 && index < 4 ? values[index] : 0;
}

char *guiEditorDraw(uint64_t editor)
{
	Editor *e = find_editor(editor);
	LinuxWindow *w = linux_window(gui.canvas);
	if (!e || !w || !w->draw) return gui_error;
	if (!(e->flags & Visible)) return NULL;
	cairo_t *cr = w->draw;
	cairo_save(cr);
	cairo_rectangle(cr, e->box[0], e->box[1], e->box[2], e->box[3]);
	cairo_clip(cr);
	cairo_font_extents_t font;
	editor_font(cr, e, &font);
	if (gui.focused == e && !(e->flags & ReadOnly)) {
		double x, y;
		caret(cr, e, &font, &x, &y);
		e->scroll_x = fmax(0, fmax(x - e->box[2] + e->size / 6, fmin(x, e->scroll_x)));
		e->scroll_y = fmax(0, fmax(y + font.height - e->box[3], fmin(y, e->scroll_y)));
	}
	cairo_translate(cr, e->box[0] - e->scroll_x, e->box[1] - e->scroll_y);
	double y = 0;
	size_t left, right;
	range(e, &left, &right);
	bool placeholder = !e->text[0] && e->placeholder;
	char *text = placeholder ? e->placeholder : e->text;
	for (size_t start = 0; y < e->scroll_y + e->box[3]; y += font.height) {
		size_t end = end_of_line(text, start);
		if (y + font.height >= e->scroll_y) {
			if (!placeholder && gui.focused == e && left < right && right > start && left < end) {
				double x = advance(cr, text, start, left > start ? left : start);
				double edge = advance(cr, text, start, right < end ? right : end);
				cairo_set_source_rgba(cr, 0.23, 0.40, 0.65, 0.9);
				cairo_rectangle(cr, x, y, edge - x, font.height);
				cairo_fill(cr);
			}
			char saved = text[end];
			text[end] = '\0';
			cairo_set_source_rgba(cr, e->colour[0], e->colour[1], e->colour[2], e->colour[3] * (placeholder ? 0.6 : 1));
			cairo_move_to(cr, 0, y + font.ascent);
			cairo_show_text(cr, text + start);
			text[end] = saved;
		}
		if (!text[end]) break;
		start = end + 1;
	}
	cairo_restore(cr);
	cairo_status_t status = cairo_status(cr);
	return status == CAIRO_STATUS_SUCCESS ? NULL : (char *)cairo_status_to_string(status);
}

bool guiEditorScroll(uint64_t editor, double x, double y)
{
	Editor *e = find_editor(editor);
	if (!e || !(e->flags & Multiline)) return false;
	cairo_font_extents_t font;
	cairo_t *cr = measure_editor(e, &font);
	cairo_destroy(cr);
	double max_y = fmax(0, (line_count(e->text, strlen(e->text)) + 1) * font.height - e->box[3]);
	e->scroll_y = fmin(max_y, fmax(0, e->scroll_y - y * font.height * 3));
	e->scroll_x = fmax(0, e->scroll_x - x * e->size * 3);
	return true;
}

bool guiEditorPointer(uint64_t editor, int64_t kind, double x, double y, int64_t clicks, uint64_t modifiers)
{
	Editor *e = find_editor(editor);
	if (!e || (kind != 2 && !e->selecting)) return false;
	if (kind == 3) e->selecting = false;
	cairo_font_extents_t font;
	cairo_t *cr = measure_editor(e, &font);
	x += e->scroll_x - e->box[0];
	y += e->scroll_y - e->box[1];
	size_t start = 0, end = end_of_line(e->text, start);
	for (double offset = font.height; y >= offset && e->text[end]; offset += font.height) {
		start = end + 1;
		end = end_of_line(e->text, start);
	}
	double before = 0;
	size_t at = start;
	while (at < end) {
		size_t next = utf8_next(e->text, at);
		double after = advance(cr, e->text, start, next);
		if (x < (before + after) / 2) break;
		before = after;
		at = next;
	}
	cairo_destroy(cr);
	e->cursor = at;
	if (kind == 2) {
		e->selecting = true;
		if (!(modifiers & 131072u)) e->anchor = at;
		if (clicks >= 2) { e->anchor = start; e->cursor = end; e->selecting = false; }
	}
	return true;
}

#include "linux_desktop_features.c"
