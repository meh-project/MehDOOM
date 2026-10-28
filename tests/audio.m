#include "../audio/audio.m"
void NativeSuspendOutput(void) { [doomAudioEngine stop]; }
static AVAudioEngine *testUnavailableEngine;
void NativeLoseOutput(void) { testUnavailableEngine=doomAudioEngine; doomAudioEngine=nil; }
void NativeRestoreOutput(void) { doomAudioEngine=testUnavailableEngine; testUnavailableEngine=nil; }
char *NativeCheckAudible(void) {
	@autoreleasepool {
		AVAudioPCMBuffer *buffer=[[[AVAudioPCMBuffer alloc] initWithPCMFormat:doomAudioEngine.manualRenderingFormat frameCapacity:1024] autorelease];
		double energy=0;
		for (int i=0;i<8;i++) {
			NSError *error=nil;
			if ([doomAudioEngine renderOffline:1024 toBuffer:buffer error:&error]==AVAudioEngineManualRenderingStatusError) { return doomAudioFailure(@"render resumed output",error); }
			for (AVAudioFrameCount frame=0;frame<buffer.frameLength;frame++) { energy+=fabs(buffer.floatChannelData[0][frame])+fabs(buffer.floatChannelData[1][frame]); }
		}
		return energy>0.01?NULL:"resumed output rendered silence";
	}
}
uint64_t NativeVoiceTicket(int64_t slot) { return slot>=0 && slot<16?atomic_load(&doomAudioVoiceTokens[slot]):0; }
int64_t NativeVoiceClock(int64_t slot) {
	if (slot<0 || slot>=16) { return -1; }
	return (int64_t)atomic_load(&doomAudioVoiceState[slot].clock);
}
char *NativeCheckVoiceParams(int64_t slot,double gain,double pan) {
	if (slot<0 || slot>=16 || !doomAudioVoicePlaying(slot)) { return "expected active sound voice"; }
	if (fabs(doomAudioVoices[slot].volume-gain)>0.000001) { return "native gain differs from integer sound volume"; }
	if (fabs(doomAudioVoices[slot].pan-pan)>0.000001) { return "native pan differs from original separation"; }
	return NULL;
}
char *NativeDrainVoice(int64_t slot) {
	@autoreleasepool {
		AVAudioPCMBuffer *buffer=[[[AVAudioPCMBuffer alloc] initWithPCMFormat:doomAudioEngine.manualRenderingFormat frameCapacity:4096] autorelease];
		for (int i=0;i<24 && doomAudioVoicePlaying(slot);i++) {
			NSError *error=nil; AVAudioEngineManualRenderingStatus status=[doomAudioEngine renderOffline:4096 toBuffer:buffer error:&error];
			if (status==AVAudioEngineManualRenderingStatusError) { return doomAudioFailure(@"drain offline voice",error); }
			CFRunLoopRunInMode(kCFRunLoopDefaultMode,0.002,false);
		}
		return doomAudioVoicePlaying(slot)?"completed sound voice did not retire":NULL;
	}
}
char *NativeCheckReusedVoice(uint64_t buffer) {
	char *error=doomAudioPlayVoice(buffer,7,0.5,0); if (error) { return error; }
	error=doomAudioPlayVoice(buffer,7,0.5,0); if (error) { return error; }
	CFRunLoopRunInMode(kCFRunLoopDefaultMode,0.01,false);
	if (!doomAudioVoicePlaying(7)) { return "superseded playback retired a reused voice"; }
	doomAudioStopVoice(7); return doomAudioVoicePlaying(7)?"stopped reused voice stayed active":NULL;
}
char *NativeOutputActive(void) {
	if (!doomAudioEngine.isRunning || !doomMusicSequence.isPlaying) { return "music or engine stopped during playback"; }
	for (int i=0;i<16;i++) { if (doomAudioVoicePlaying(i)) { return NULL; } }
	return "sound effects stopped during playback";
}
char *NativeAudioChecks(void) {
	@autoreleasepool {
		char *error=doomAudioOpen(true); if (error) { return error; }
		if (!doomAudioOpen(true)) { doomAudioClose(); return "duplicate audio open was accepted"; }
		uint8_t samples[4096]; for (int i=0;i<2048;i++) { int16_t value=(i%64<32)?12000:-12000; samples[i*2]=value&255; samples[i*2+1]=(value>>8)&255; }
		meh_list pcm={0}; pcm.length=sizeof samples; pcm.items=(int64_t *)samples; meh_ret_doomAudioLoad loaded={0}; doomAudioLoad(&pcm,&loaded);
		if (loaded.f1) { doomAudioClose(); return loaded.f1; }
		error=doomAudioPlay(loaded.f0,1,0.5,1.0); if (error) { doomAudioClose(); return error; }
		AVAudioFormat *format=doomAudioEngine.manualRenderingFormat;
		AVAudioPCMBuffer *buffer=[[[AVAudioPCMBuffer alloc] initWithPCMFormat:format frameCapacity:4096] autorelease]; NSError *nativeError=nil;
		double left=0,right=0;
		for (int attempt=0;attempt<4;attempt++) {
			AVAudioEngineManualRenderingStatus status=[doomAudioEngine renderOffline:512 toBuffer:buffer error:&nativeError];
			if (status==AVAudioEngineManualRenderingStatusError) { error=doomAudioFailure(@"render offline",nativeError); break; }
			for (AVAudioFrameCount i=0;i<buffer.frameLength;i++) { left+=fabs(buffer.floatChannelData[0][i]); right+=fabs(buffer.floatChannelData[1][i]); }
		}
		if (!error && (right<=1 || right<=left*2)) { error="native sound did not reach the right stereo channel"; }
		doomAudioStop();
		if (!error && doomAudioVoicePlaying(0)) { error="stopped sound voice is still playing"; }
		if (!error && !doomAudioPlay(loaded.f0,1,2,0)) { error="invalid sound gain was accepted"; }
		if (!error) {
			uint8_t song[]={'M','T','h','d',0,0,0,6,0,0,0,1,0,70,'M','T','r','k',0,0,0,15,0,192,0,0,144,60,100,70,128,60,0,0,255,47,0};
			meh_list midi={0}; midi.items=(int64_t *)song; midi.length=sizeof song;
			error=doomMusicLoad(&midi);
			if (!error && (doomMusicSequence.tracks.count!=1 || !doomMusicSequence.tracks[0].isLoopingEnabled || doomMusicSequence.tracks[0].numberOfLoops!=AVMusicTrackLoopCountForever)) { error="music track did not configure continuous looping"; }
			if (!error) {
				// A preceding score can finish muted or hard-panned. Loading the
				// next score must restore default channel volume and balance.
				[doomMusicInstrument sendController:7 withValue:0 onChannel:0];
				[doomMusicInstrument sendController:10 withValue:0 onChannel:0]; doomMusicReset(); left=0; right=0;
				doomMusicMixer.outputVolume=0.5; [doomMusicInstrument startNote:69 withVelocity:100 onChannel:0]; double energy=0;
				for (int attempt=0;attempt<8;attempt++) {
					AVAudioEngineManualRenderingStatus status=[doomAudioEngine renderOffline:1024 toBuffer:buffer error:&nativeError];
					if (status==AVAudioEngineManualRenderingStatusError) { error=doomAudioFailure(@"render MIDI",nativeError); break; }
					for (AVAudioFrameCount i=0;i<buffer.frameLength;i++) { left+=fabs(buffer.floatChannelData[0][i]); right+=fabs(buffer.floatChannelData[1][i]); }
					energy=left+right;
				}
				if (!error && energy<=1) { error="system MIDI synthesiser produced no audio"; }
				if (!error && (left>right*2 || right>left*2)) { error="music reset retained the preceding score's stereo pan"; }
				doomMusicSilence();
				if (!error) { error=doomMusicControl(0.5,true); }
				if (!error) { error=doomMusicControl(0.5,false); }
				if (!error && (doomMusicSequence.isPlaying || doomMusicMixer.outputVolume!=0)) { error="music did not pause and silence on focus loss"; }
				if (!error) { error=doomMusicControl(0,true); }
				if (!error && doomMusicMixer.outputVolume!=0) { error="music mute failed"; }
				// Replace a playing score, as title/new-game and map transitions do.
				for (int change=0;change<3 && !error;change++) {
					[doomMusicSequence stop]; MusicTrack tempo=NULL;
					if (MusicSequenceGetTempoTrack(doomAudioEngine.musicSequence,&tempo)!=noErr || MusicTrackNewExtendedTempoEvent(tempo,0,60)!=noErr) { error="could not prepare preceding score tempo"; break; }
					error=doomMusicLoad(&midi);
					if (!error) { error=doomMusicControl(0.5,true); }
					if (!error && (!doomAudioEngine.isRunning || !doomMusicSequence.isPlaying)) { error="music transition stopped playback"; }
					if (!error && !doomAudioEngine.musicSequence) { error="music transition detached the replacement score from the audio engine"; }
					if (!error && doomMusicSequence.tracks.count!=1) { error="music reload retained tracks from the preceding score"; }
					Float64 seconds=0;
					if (!error && (MusicSequenceGetSecondsForBeats(doomAudioEngine.musicSequence,1,&seconds)!=noErr || fabs(seconds-0.5)>0.000001)) { error="music reload retained tempo events from the preceding score"; }
					if (!error) { error=doomAudioPlay(loaded.f0,1,0.5,0); }
				}
			}
		}
		doomAudioClose();
		if (!error && !doomAudioPlay(loaded.f0,1,1,0)) { error="closed output accepted sound playback"; }
		doomAudioClose(); return error;
	}
}

uint64_t NativeStreamGeneration(void) { DoomStream *s=atomic_load(&doomStream); return s?s->generation:0; }
int64_t NativeStreamBuffered(void) { DoomStream *s=atomic_load(&doomStream); return s?(int64_t)(atomic_load(&s->write)-atomic_load(&s->read)):0; }
int64_t NativeStreamRead(void) { DoomStream *s=atomic_load(&doomStream); return s?(int64_t)atomic_load(&s->read):0; }
char *NativeRenderStream(bool audible,bool stereo) {
	@autoreleasepool {
		AVAudioPCMBuffer *buffer=[[[AVAudioPCMBuffer alloc] initWithPCMFormat:doomAudioEngine.manualRenderingFormat frameCapacity:1024] autorelease];
		double energy=0,difference=0;
		for(int attempt=0;attempt<8;attempt++) {
			NSError *error=nil;
			if ([doomAudioEngine renderOffline:1024 toBuffer:buffer error:&error]==AVAudioEngineManualRenderingStatusError) { return doomAudioFailure(@"render streamed music",error); }
			for(AVAudioFrameCount i=0;i<buffer.frameLength;i++) {
				float l=buffer.floatChannelData[0][i],r=buffer.floatChannelData[1][i]; energy+=fabs(l)+fabs(r); difference+=fabs(l-r);
			}
		}
		if (audible && energy<1) { return "streamed music rendered silence"; }
		if (!audible && energy>0.001) { return "paused or stopped music remained audible"; }
		if (stereo && difference<1) { return "streamed music lost independent stereo channels"; }
		return NULL;
	}
}
bool NativePreviewStreamActive(void) {
	DoomStream *stream=atomic_load(&doomStream);
	return doomAudioEngine.isRunning && stream && atomic_load(&stream->active) && !atomic_load(&stream->cancelled) && !atomic_load(&stream->failed);
}
bool NativeAudioOnMainThread(void) { return [NSThread isMainThread]; }
