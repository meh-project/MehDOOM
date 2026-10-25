#import <AVFAudio/AVFAudio.h>
#include <stdint.h>
#include <math.h>
#include <stdatomic.h>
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
static AVAudioPlayerNode *doomAudioVoices[16];
static int64_t doomAudioSources[16];
static uint64_t doomAudioNext;
static atomic_uint_fast64_t doomAudioTicket;
static atomic_uint_fast64_t doomAudioVoiceTokens[16];
static char doomAudioError[1024];
static char *doomAudioFailure(NSString *operation,NSError *error) {
	snprintf(doomAudioError,sizeof doomAudioError,"sound: %s: %s",operation.UTF8String,error?error.localizedDescription.UTF8String:"audio device is unavailable");
	return doomAudioError;
}
void doomAudioStop(void);
static char *doomAudioEnsureRunning(void);
#include "music.m"
static char *doomAudioEnsureRunning(void) {
	if (!doomAudioEngine) { return "sound: output is closed"; }
	if (doomAudioEngine.isRunning) { return NULL; }
	// A shared-engine restart invalidates the old player timelines. Discard
	// those voices once here; ordinary sound retriggers keep their clocks.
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
	atomic_store(&doomAudioVoiceTokens[slot],0); [doomAudioVoices[slot] stop]; doomAudioSources[slot]=0;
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
	doomMusicClose();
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
				doomAudioVoices[i]=[[AVAudioPlayerNode alloc] init]; [doomAudioEngine attachNode:doomAudioVoices[i]];
				[doomAudioEngine connect:doomAudioVoices[i] to:doomAudioEngine.mainMixerNode format:doomAudioFormat];
			}
			NSError *error=nil;
			doomMusicInitialise();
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
		AVAudioPlayerNode *voice=doomAudioVoices[slot]; voice.volume=(float)gain; voice.pan=(float)pan;
		uint_fast64_t ticket=atomic_fetch_add(&doomAudioTicket,1)+1; atomic_store(&doomAudioVoiceTokens[slot],ticket);
		// Retire when rendering finishes, as the SDL mixer does, rather than
		// waiting for hardware output latency. Tokens protect rapid voice reuse.
		// Interrupt the buffer, not the player clock: stop/play on every short
		// chainsaw/chaingun retrigger introduces hardware-output startup gaps.
		[voice scheduleBuffer:[doomAudioBuffers objectAtIndex:buffer-1] atTime:nil options:AVAudioPlayerNodeBufferInterrupts completionCallbackType:AVAudioPlayerNodeCompletionDataRendered completionHandler:^(AVAudioPlayerNodeCompletionCallbackType type) {
			(void)type; uint_fast64_t expected=ticket; atomic_compare_exchange_strong(&doomAudioVoiceTokens[slot],&expected,0);
		}]; if (!voice.isPlaying) { [voice play]; } return NULL;
	}
}
char *doomAudioPlay(uint64_t buffer,int64_t source,double gain,double pan) {
	int slot=(int)(doomAudioNext++%16);
	if (source) { for (int i=0;i<16;i++) { if (doomAudioVoicePlaying(i) && doomAudioSources[i]==source) { slot=i; break; } } }
	char *error=doomAudioPlayVoice(buffer,slot,gain,pan); if (!error) { doomAudioSources[slot]=source; } return error;
}
