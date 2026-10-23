#include "../audio/audio.m"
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
		if (!error && doomAudioVoices[0].isPlaying) { error="stopped sound voice is still playing"; }
		if (!error && !doomAudioPlay(loaded.f0,1,2,0)) { error="invalid sound gain was accepted"; }
		doomAudioClose();
		if (!error && !doomAudioPlay(loaded.f0,1,1,0)) { error="closed output accepted sound playback"; }
		doomAudioClose(); return error;
	}
}
