#include <SDL3/SDL.h>
#include <fluidsynth.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>
#ifndef _WIN32
#include <unistd.h>
#endif
#include "meh_bridge.h"

enum { Rate = 44100, Voices = 16, Chunk = 1024, StreamFrames = 65536 };

typedef struct Sample {
	struct Sample *next;
	uint64_t id;
	size_t frames;
	float pcm[];
} Sample;

typedef struct {
	Sample *sample;
	size_t position;
	float left, right;
	int64_t source;
} Voice;

static struct {
	SDL_AudioStream *device, *converter;
	SDL_Mutex *lock;
	Sample *samples;
	Voice voices[Voices];
	fluid_settings_t *settings;
	fluid_synth_t *synth;
	fluid_player_t *player;
	uint64_t next_sample, next_voice, generation;
	int source_rate, source_channels;
	bool active, cancelled;
	float volume;
	char stream_error[1024];
} audio;
static uint64_t next_generation;

static void mix(float *out, int frames)
{
	memset(out, 0, (size_t)frames * 2 * sizeof *out);
	if (audio.active && audio.converter && !audio.cancelled && !audio.stream_error[0]) {
		int bytes = SDL_GetAudioStreamData(audio.converter, out, frames * 2 * sizeof *out);
		for (int i = 0; i < bytes / (int)sizeof *out; i++) out[i] *= audio.volume;
	} else if (audio.active && !audio.converter && audio.player) {
		fluid_synth_write_float(audio.synth, frames, out, 0, 2, out, 1, 2);
		for (int i = 0; i < frames * 2; i++) out[i] *= audio.volume;
	}
	for (int slot = 0; slot < Voices; slot++) {
		Voice *voice = &audio.voices[slot];
		if (!voice->sample) continue;
		size_t count = voice->sample->frames - voice->position;
		if (count > (size_t)frames) count = (size_t)frames;
		for (size_t i = 0; i < count; i++) {
			float pcm = voice->sample->pcm[voice->position + i];
			out[i*2] += pcm * voice->left;
			out[i*2+1] += pcm * voice->right;
		}
		voice->position += count;
		if (voice->position == voice->sample->frames) *voice = (Voice){0};
	}
	for (int i = 0; i < frames * 2; i++) out[i] = fmaxf(-1, fminf(1, out[i]));
}

static void SDLCALL provide_audio(void *user, SDL_AudioStream *device, int additional, int total)
{
	(void)user;
	(void)total;
	float pcm[Chunk * 2];
	while (additional > 0) {
		int frames = (additional + 7) / 8;
		if (frames > Chunk) frames = Chunk;
		SDL_LockMutex(audio.lock);
		mix(pcm, frames);
		SDL_UnlockMutex(audio.lock);
		int bytes = frames * 2 * sizeof(float);
		if (!SDL_PutAudioStreamData(device, pcm, bytes)) break;
		additional -= bytes;
	}
}

char *doomAudioOpen(bool manual)
{
	if (audio.lock) return "sound: output is already open";
	if (!SDL_InitSubSystem(SDL_INIT_AUDIO)) return (char *)SDL_GetError();
	audio.lock = SDL_CreateMutex();
	if (audio.lock && manual) return NULL;
	SDL_AudioSpec format = {.format = SDL_AUDIO_F32, .channels = 2, .freq = Rate};
	if (audio.lock)
		audio.device = SDL_OpenAudioDeviceStream(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, &format, provide_audio, NULL);
	if (audio.device && SDL_ResumeAudioStreamDevice(audio.device)) return NULL;
	static char failure[512];
	SDL_snprintf(failure, sizeof failure, "sound: %s", SDL_GetError());
	if (audio.device) SDL_DestroyAudioStream(audio.device);
	if (audio.lock) SDL_DestroyMutex(audio.lock);
	memset(&audio, 0, sizeof audio);
	SDL_QuitSubSystem(SDL_INIT_AUDIO);
	return failure;
}

void doomAudioClose(void)
{
	if (!audio.lock) return;
	if (audio.device) SDL_DestroyAudioStream(audio.device);
	if (audio.converter) SDL_DestroyAudioStream(audio.converter);
	if (audio.player) delete_fluid_player(audio.player);
	if (audio.synth) delete_fluid_synth(audio.synth);
	if (audio.settings) delete_fluid_settings(audio.settings);
	while (audio.samples) {
		Sample *sample = audio.samples;
		audio.samples = sample->next;
		free(sample);
	}
	SDL_DestroyMutex(audio.lock);
	memset(&audio, 0, sizeof audio);
	SDL_QuitSubSystem(SDL_INIT_AUDIO);
}

void doomAudioLoad(meh_list *pcm, meh_ret_doomAudioLoad *out)
{
	*out = (meh_ret_doomAudioLoad){0};
	if (!audio.lock || !pcm || !pcm->items || pcm->length <= 0 || pcm->length % 2 || pcm->length > Rate * 2 * 30) {
		out->f1 = "sound: invalid PCM buffer or closed output";
		return;
	}
	size_t frames = pcm->length / 2;
	Sample *sample = malloc(sizeof *sample + frames * sizeof(float));
	if (!sample) { out->f1 = "sound: could not allocate PCM buffer"; return; }
	const uint8_t *data = (const uint8_t *)pcm->items;
	for (size_t i = 0; i < frames; i++)
		sample->pcm[i] = (int16_t)(data[i*2] | data[i*2+1] << 8) / 32768.0f;
	sample->frames = frames;
	sample->id = ++audio.next_sample;
	sample->next = audio.samples;
	audio.samples = sample;
	out->f0 = sample->id;
}

static bool valid_voice(int64_t slot)
{
	return audio.lock && slot >= 0 && slot < Voices;
}

static bool valid_gain(double gain, double pan)
{
	return gain >= 0 && gain <= 1 && pan >= -1 && pan <= 1;
}

static void set_gain(Voice *voice, double gain, double pan)
{
	voice->left = (float)(gain * (1 - fmax(0, pan)));
	voice->right = (float)(gain * (1 + fmin(0, pan)));
}

static Sample *sample_by_id(uint64_t id)
{
	for (Sample *sample = audio.samples; sample; sample = sample->next) if (sample->id == id) return sample;
	return NULL;
}

char *doomAudioPlayVoice(uint64_t buffer, int64_t slot, double gain, double pan)
{
	Sample *sample = sample_by_id(buffer);
	if (!sample || !valid_voice(slot) || !valid_gain(gain, pan)) return "sound: invalid buffer, voice or gain";
	SDL_LockMutex(audio.lock);
	audio.voices[slot] = (Voice){.sample = sample};
	set_gain(&audio.voices[slot], gain, pan);
	SDL_UnlockMutex(audio.lock);
	return NULL;
}

char *doomAudioPlay(uint64_t buffer, int64_t source, double gain, double pan)
{
	Sample *sample = sample_by_id(buffer);
	if (!sample || !audio.lock || !valid_gain(gain, pan)) return "sound: invalid buffer or gain";
	SDL_LockMutex(audio.lock);
	size_t slot = audio.next_voice++ % Voices;
	for (size_t i = 0; source && i < Voices; i++) {
		if (audio.voices[i].sample && audio.voices[i].source == source) { slot = i; break; }
	}
	audio.voices[slot] = (Voice){.sample = sample, .source = source};
	set_gain(&audio.voices[slot], gain, pan);
	SDL_UnlockMutex(audio.lock);
	return NULL;
}

char *doomAudioUpdateVoice(int64_t slot, double gain, double pan)
{
	if (!valid_voice(slot) || !valid_gain(gain, pan)) return "sound: invalid voice or gain";
	SDL_LockMutex(audio.lock);
	set_gain(&audio.voices[slot], gain, pan);
	SDL_UnlockMutex(audio.lock);
	return NULL;
}

bool doomAudioVoicePlaying(int64_t slot)
{
	if (!valid_voice(slot)) return false;
	SDL_LockMutex(audio.lock);
	bool playing = audio.voices[slot].sample != NULL;
	SDL_UnlockMutex(audio.lock);
	return playing;
}

void doomAudioStopVoice(int64_t slot)
{
	if (!valid_voice(slot)) return;
	SDL_LockMutex(audio.lock);
	audio.voices[slot] = (Voice){0};
	SDL_UnlockMutex(audio.lock);
}

void doomAudioStop(void)
{
	if (!audio.lock) return;
	SDL_LockMutex(audio.lock);
	memset(audio.voices, 0, sizeof audio.voices);
	SDL_UnlockMutex(audio.lock);
}

static const char *soundfont(void)
{
#ifdef _WIN32
	const char *configured = SDL_getenv("MEHDOOM_SOUNDFONT");
	return configured && *configured ? configured : NULL;
#else
	const char *configured = getenv("MEHDOOM_SOUNDFONT");
	if (configured && *configured) return configured;
	const char *paths[] = {
		"/usr/share/sounds/sf3/default-GM.sf3",
		"/usr/share/sounds/sf2/default-GM.sf2",
		"/usr/share/sounds/sf2/FluidR3_GM.sf2",
		"/usr/share/soundfonts/default.sf2",
		"/usr/share/soundfonts/FluidR3_GM.sf2",
		"/usr/local/share/sounds/sf2/FluidR3_GM.sf2",
	};
	for (size_t i = 0; i < sizeof paths / sizeof paths[0]; i++)
		if (!access(paths[i], R_OK)) return paths[i];
	return NULL;
#endif
}

static char *open_synth(void)
{
	const char *bank = soundfont();
	if (!bank) return "music: install a General MIDI SoundFont or set MEHDOOM_SOUNDFONT";
	fluid_settings_t *settings = new_fluid_settings();
	if (!settings) return "music: could not allocate FluidSynth settings";
	fluid_settings_setnum(settings, "synth.sample-rate", Rate);
	fluid_settings_setstr(settings, "player.timing-source", "sample");
	fluid_synth_t *synth = new_fluid_synth(settings);
	if (!synth || fluid_synth_sfload(synth, bank, 1) == FLUID_FAILED) {
		if (synth) delete_fluid_synth(synth);
		delete_fluid_settings(settings);
		return "music: could not load the General MIDI SoundFont";
	}
	SDL_LockMutex(audio.lock);
	audio.settings = settings;
	audio.synth = synth;
	SDL_UnlockMutex(audio.lock);
	return NULL;
}

char *doomMusicLoad(meh_list *midi)
{
	if (!audio.lock || !midi || !midi->items || midi->length < 14 || midi->length > 4*1024*1024 ||
		memcmp(midi->items, "MThd", 4)) return "music: invalid MIDI data or closed output";
	if (!audio.synth) {
		char *error = open_synth();
		if (error) return error;
	}
	SDL_LockMutex(audio.lock);
	audio.active = false;
	if (audio.player) delete_fluid_player(audio.player);
	fluid_synth_system_reset(audio.synth);
	audio.player = new_fluid_player(audio.synth);
	char *error = NULL;
	if (!audio.player || fluid_player_add_mem(audio.player, midi->items, midi->length) == FLUID_FAILED ||
		fluid_player_set_loop(audio.player, -1) == FLUID_FAILED || fluid_player_play(audio.player) == FLUID_FAILED) {
		if (audio.player) delete_fluid_player(audio.player);
		audio.player = NULL;
		error = "music: could not load MIDI score";
	}
	SDL_UnlockMutex(audio.lock);
	return error;
}

char *doomMusicControl(double volume, bool active)
{
	if (!audio.lock || !(volume >= 0 && volume <= 1)) return "music: invalid gain or closed output";
	SDL_LockMutex(audio.lock);
	audio.volume = (float)volume;
	audio.active = active;
	SDL_UnlockMutex(audio.lock);
	return NULL;
}

void doomStreamOpen(int64_t rate, int64_t channels, meh_ret_doomStreamOpen *out)
{
	*out = (meh_ret_doomStreamOpen){0};
	if (!audio.lock || audio.converter || rate < 8000 || rate > 192000 || channels < 1 || channels > 2) {
		out->f1 = "music: invalid stream format, closed output or stream already in use";
		return;
	}
	SDL_AudioSpec input = {.format = SDL_AUDIO_F32, .channels = (int)channels, .freq = (int)rate};
	SDL_AudioSpec output = {.format = SDL_AUDIO_F32, .channels = 2, .freq = Rate};
	SDL_AudioStream *converter = SDL_CreateAudioStream(&input, &output);
	if (!converter) { out->f1 = (char *)SDL_GetError(); return; }
	SDL_LockMutex(audio.lock);
	audio.converter = converter;
	audio.generation = ++next_generation;
	audio.source_rate = (int)rate;
	audio.source_channels = (int)channels;
	audio.active = false;
	audio.cancelled = false;
	audio.stream_error[0] = '\0';
	out->f0 = audio.generation;
	SDL_UnlockMutex(audio.lock);
}

static bool current(uint64_t generation)
{
	return audio.converter && generation == audio.generation && !audio.cancelled;
}

bool doomStreamCurrent(uint64_t generation)
{
	if (!audio.lock) return false;
	SDL_LockMutex(audio.lock);
	bool active = current(generation);
	SDL_UnlockMutex(audio.lock);
	return active;
}

void doomStreamPush(uint64_t generation, meh_list *pcm, meh_ret_doomStreamPush *out)
{
	*out = (meh_ret_doomStreamPush){0};
	if (!audio.lock) return;
	SDL_LockMutex(audio.lock);
	int channels = audio.source_channels;
	if (current(generation)) {
		if (!pcm || !pcm->items || pcm->length <= 0 || pcm->length % channels || pcm->length > Chunk * channels) {
			out->f1 = "music: invalid stream chunk";
		} else {
			int limit = StreamFrames * audio.source_rate / (double)Rate;
			int queued = SDL_GetAudioStreamQueued(audio.converter);
			if (queued < 0) out->f1 = "music: could not inspect stream buffer";
			else if (queued / (channels * (int)sizeof(float)) + (int)pcm->length / channels <= limit) {
				float data[Chunk * 2];
				const double *samples = (const double *)pcm->items;
				for (size_t i = 0; i < pcm->length; i++) {
					data[i] = (float)samples[i];
					if (!isfinite(data[i])) { out->f1 = "music: non-finite stream sample"; break; }
				}
				if (!out->f1) {
					out->f0 = SDL_PutAudioStreamData(audio.converter, data, pcm->length * sizeof(float));
					if (!out->f0) out->f1 = "music: could not queue stream samples";
				}
			}
		}
	}
	SDL_UnlockMutex(audio.lock);
}

void doomStreamFinish(uint64_t generation)
{
	if (!audio.lock) return;
	SDL_LockMutex(audio.lock);
	if (current(generation) && !SDL_FlushAudioStream(audio.converter))
		SDL_snprintf(audio.stream_error, sizeof audio.stream_error, "music: could not finish stream");
	SDL_UnlockMutex(audio.lock);
}

void doomStreamFail(uint64_t generation, char *message)
{
	if (!audio.lock) return;
	SDL_LockMutex(audio.lock);
	if (current(generation))
		SDL_snprintf(audio.stream_error, sizeof audio.stream_error, "music: %.980s", message);
	SDL_UnlockMutex(audio.lock);
}

char *doomStreamError(void)
{
	if (!audio.lock) return NULL;
	static char message[1024];
	SDL_LockMutex(audio.lock);
	memcpy(message, audio.stream_error, sizeof message);
	SDL_UnlockMutex(audio.lock);
	return message[0] ? message : NULL;
}

void doomStreamCancel(void)
{
	if (!audio.lock) return;
	SDL_LockMutex(audio.lock);
	audio.cancelled = true;
	audio.active = false;
	SDL_UnlockMutex(audio.lock);
}

void doomStreamDispose(void)
{
	if (!audio.lock) return;
	SDL_LockMutex(audio.lock);
	if (audio.converter) SDL_DestroyAudioStream(audio.converter);
	audio.converter = NULL;
	audio.stream_error[0] = '\0';
	SDL_UnlockMutex(audio.lock);
}
