#import <AVFAudio/AVFAudio.h>
#import <AudioToolbox/AudioToolbox.h>
#include <stdint.h>
#include <math.h>
#include <stdatomic.h>
#include <string.h>
#define Point MehImagePoint
#define Rect MehImageRect
#include "meh_bridge.h"
#undef Point
#undef Rect

// AVAudioEngine performs platform playback and device rate conversion. Every
// voice receives checked 44.1 kHz mono PCM decoded/resampled by the Meh engine.
static AVAudioEngine *doomAudioEngine;
static AVAudioFormat *doomAudioFormat;
static NSMutableArray<AVAudioPCMBuffer *> *doomAudioBuffers;
static AVAudioSourceNode *doomAudioVoices[16];
static int64_t doomAudioSources[16];
static uint64_t doomAudioNext;
static atomic_uint_fast64_t doomAudioTicket;
static atomic_uint_fast64_t doomAudioVoiceTokens[16];
// The main thread publishes a complete replacement between odd/even versions.
// The render thread keeps its previous source if publication is in progress;
// it never waits, allocates, or sends Objective-C messages.
typedef struct {
	atomic_uint_fast64_t version;
	_Atomic(const float *) samples;
	atomic_uint frames;
	atomic_uint_fast64_t clock;
	uint_fast64_t renderedVersion, ticket;
	const float *renderedSamples;
	uint32_t renderedFrames, position;
} DoomAudioVoice;
static DoomAudioVoice doomAudioVoiceState[16];
static void doomAudioSetVoice(int slot,const float *samples,uint32_t frames,uint_fast64_t ticket) {
	DoomAudioVoice *voice=&doomAudioVoiceState[slot];
	atomic_fetch_add(&voice->version,1);
	atomic_store(&voice->samples,samples); atomic_store(&voice->frames,frames);
	atomic_store(&doomAudioVoiceTokens[slot],ticket);
	atomic_fetch_add(&voice->version,1);
}
static OSStatus doomAudioRenderVoice(int slot,BOOL *isSilence,AVAudioFrameCount frames,AudioBufferList *output) {
	DoomAudioVoice *voice=&doomAudioVoiceState[slot];
	uint_fast64_t version=atomic_load(&voice->version);
	if (!(version&1) && version!=voice->renderedVersion) {
		const float *samples=atomic_load(&voice->samples); uint32_t count=atomic_load(&voice->frames);
		uint_fast64_t ticket=atomic_load(&doomAudioVoiceTokens[slot]);
		if (version==atomic_load(&voice->version)) {
			voice->renderedVersion=version; voice->renderedSamples=samples;
			voice->renderedFrames=count; voice->position=0; voice->ticket=ticket;
		}
	}
	for (UInt32 i=0;i<output->mNumberBuffers;i++) { memset(output->mBuffers[i].mData,0,output->mBuffers[i].mDataByteSize); }
	uint32_t count=voice->renderedFrames-voice->position; if (count>frames) { count=frames; }
	if (count) {
		memcpy(output->mBuffers[0].mData,voice->renderedSamples+voice->position,count*sizeof(float)); voice->position+=count;
	}
	*isSilence=count==0; atomic_fetch_add(&voice->clock,frames);
	if (voice->ticket && voice->position==voice->renderedFrames) {
		uint_fast64_t expected=voice->ticket; atomic_compare_exchange_strong(&doomAudioVoiceTokens[slot],&expected,0);
		voice->ticket=0;
	}
	return noErr;
}
static char doomAudioError[1024];
static char *doomAudioFailure(NSString *operation,NSError *error) {
	snprintf(doomAudioError,sizeof doomAudioError,"sound: %s: %s",operation.UTF8String,error?error.localizedDescription.UTF8String:"audio device is unavailable");
	return doomAudioError;
}
void doomAudioStop(void);
static char *doomAudioEnsureRunning(void);
#include "stream.m"
#include "music.m"
static char *doomAudioEnsureRunning(void) {
	if (!doomAudioEngine) { return "sound: output is closed"; }
	if (doomAudioEngine.isRunning) { return NULL; }
	// Discard pending effects once when the shared engine restarts. Ordinary
	// retriggers replace their source at a render boundary without a silence gap.
	doomAudioStop();
	BOOL resumeMusic=doomMusicSequence.isPlaying;
	if (resumeMusic) { doomMusicPosition=doomMusicSequence.currentPositionInBeats; [doomMusicSequence stop]; }
	NSError *error=nil; [doomAudioEngine prepare];
	if (![doomAudioEngine startAndReturnError:&error]) { return doomAudioFailure(@"resume output",error); }
	if (resumeMusic) {
		doomMusicSequence.currentPositionInBeats=doomMusicPosition;
		if (![doomMusicSequence startAndReturnError:&error]) { return doomAudioFailure(@"resume MIDI score",error); }
	}
	return NULL;
}
void doomAudioStopVoice(int64_t slot) {
	if (slot<0 || slot>=16) { return; }
	doomAudioSetVoice((int)slot,NULL,0,0); doomAudioSources[slot]=0;
}
bool doomAudioVoicePlaying(int64_t slot) {
	return doomAudioEngine.isRunning && slot>=0 && slot<16 && atomic_load(&doomAudioVoiceTokens[slot])!=0;
}
void doomAudioStop(void) {
	for (int i=0;i<16;i++) { doomAudioStopVoice(i); }
}
void doomAudioClose(void) {
	// Quiesce the render callback before disposing its sequencer/AudioToolbox
	// graph. Releasing the sequence with live hardware IO can deadlock StopIO.
	[doomMusicSequence stop]; doomAudioStop(); [doomAudioEngine stop];
	doomMusicClose(); doomStreamClose();
	for (int i=0;i<16;i++) { [doomAudioVoices[i] release]; doomAudioVoices[i]=nil; }
	[doomAudioEngine release]; doomAudioEngine=nil;
	[doomAudioBuffers release]; doomAudioBuffers=nil; [doomAudioFormat release]; doomAudioFormat=nil;
}
char *doomAudioOpen(bool manual) {
	@autoreleasepool {
		if (doomAudioEngine) { return "sound: output is already open"; }
		@try {
			doomAudioEngine=[[AVAudioEngine alloc] init]; doomAudioFormat=[[AVAudioFormat alloc] initStandardFormatWithSampleRate:44100 channels:1];
			doomAudioBuffers=[[NSMutableArray alloc] init]; doomAudioNext=0;
			for (int i=0;i<16;i++) {
				DoomAudioVoice *voice=&doomAudioVoiceState[i];
				atomic_store(&voice->version,0); atomic_store(&voice->samples,NULL); atomic_store(&voice->frames,0); atomic_store(&voice->clock,0);
				voice->renderedVersion=0; voice->ticket=0; voice->renderedSamples=NULL; voice->renderedFrames=0; voice->position=0;
				atomic_store(&doomAudioVoiceTokens[i],0);
				doomAudioVoices[i]=[[AVAudioSourceNode alloc] initWithFormat:doomAudioFormat renderBlock:^OSStatus(BOOL *silence,const AudioTimeStamp *time,AVAudioFrameCount frames,AudioBufferList *output) {
					(void)time; return doomAudioRenderVoice(i,silence,frames,output);
				}]; [doomAudioEngine attachNode:doomAudioVoices[i]];
				[doomAudioEngine connect:doomAudioVoices[i] to:doomAudioEngine.mainMixerNode format:doomAudioFormat];
			}
			NSError *error=nil;
			doomMusicInitialise(); doomStreamInitialise();
			if (manual) {
				AVAudioFormat *format=[[[AVAudioFormat alloc] initStandardFormatWithSampleRate:44100 channels:2] autorelease];
				if (![doomAudioEngine enableManualRenderingMode:AVAudioEngineManualRenderingModeOffline format:format maximumFrameCount:4096 error:&error]) { doomAudioClose(); return doomAudioFailure(@"configure offline output",error); }
			}
			[doomAudioEngine prepare];
			if (![doomAudioEngine startAndReturnError:&error]) { doomAudioClose(); return doomAudioFailure(@"start output",error); }
			return NULL;
		} @catch (NSException *exception) {
			snprintf(doomAudioError,sizeof doomAudioError,"sound: %s",exception.reason.UTF8String); doomAudioClose(); return doomAudioError;
		}
	}
}
void doomAudioLoad(meh_list *pcm,meh_ret_doomAudioLoad *out) {
	out->f0=0; out->f1=NULL;
	@autoreleasepool {
		if (!doomAudioEngine || !pcm || !pcm->items || pcm->length<=0 || pcm->length%2 || pcm->length>44100*2*30) { out->f1="sound: invalid PCM buffer or closed output"; return; }
		AVAudioFrameCount frames=(AVAudioFrameCount)(pcm->length/2);
		AVAudioPCMBuffer *buffer=[[AVAudioPCMBuffer alloc] initWithPCMFormat:doomAudioFormat frameCapacity:frames];
		if (!buffer) { out->f1="sound: could not allocate PCM buffer"; return; }
		buffer.frameLength=frames; const uint8_t *data=(const uint8_t *)pcm->items; float *samples=buffer.floatChannelData[0];
		for (AVAudioFrameCount i=0;i<frames;i++) { samples[i]=(float)(int16_t)(data[i*2]|data[i*2+1]<<8)/32768.0f; }
		[doomAudioBuffers addObject:buffer]; [buffer release]; out->f0=doomAudioBuffers.count;
	}
}
char *doomAudioUpdateVoice(int64_t slot,double gain,double pan) {
	if (!doomAudioEngine) { return "sound: output is closed"; }
	if (slot<0 || slot>=16) { return "sound: invalid voice index"; }
	if (!isfinite(gain) || !isfinite(pan) || gain<0 || gain>1 || pan< -1 || pan>1) { return "sound: invalid volume or pan"; }
	char *error=doomAudioEnsureRunning(); if (error) { return error; }
	if (doomAudioVoicePlaying(slot)) { doomAudioVoices[slot].volume=(float)gain; doomAudioVoices[slot].pan=(float)pan; }
	return NULL;
}
char *doomAudioPlayVoice(uint64_t buffer,int64_t slot,double gain,double pan) {
	@autoreleasepool {
		if (!doomAudioEngine || !buffer || buffer>doomAudioBuffers.count) { return "sound: invalid sound buffer or closed output"; }
		if (slot<0 || slot>=16) { return "sound: invalid voice index"; }
		if (!isfinite(gain) || !isfinite(pan) || gain<0 || gain>1 || pan< -1 || pan>1) { return "sound: invalid volume or pan"; }
		char *error=doomAudioEnsureRunning(); if (error) { return error; }
		AVAudioSourceNode *voice=doomAudioVoices[slot]; voice.volume=(float)gain; voice.pan=(float)pan;
		AVAudioPCMBuffer *pcm=[doomAudioBuffers objectAtIndex:buffer-1];
		uint_fast64_t ticket=atomic_fetch_add(&doomAudioTicket,1)+1;
		// Replace at the next render boundary; queued-player interruption cuts
		// out already-prefetched samples before the new buffer becomes audible.
		doomAudioSetVoice((int)slot,pcm.floatChannelData[0],pcm.frameLength,ticket); return NULL;
	}
}
char *doomAudioPlay(uint64_t buffer,int64_t source,double gain,double pan) {
	int slot=(int)(doomAudioNext++%16);
	if (source) { for (int i=0;i<16;i++) { if (doomAudioVoicePlaying(i) && doomAudioSources[i]==source) { slot=i; break; } } }
	char *error=doomAudioPlayVoice(buffer,slot,gain,pan); if (!error) { doomAudioSources[slot]=source; } return error;
}
