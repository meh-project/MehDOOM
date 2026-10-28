// Test-only libvorbis 1.3.7 oracle. Generated fixtures are CC0 waveforms.
#include <vorbis/vorbisfile.h>
#include <stdio.h>
#include <stdint.h>
int main(int argc,char **argv) {
	if(argc!=2)return 2;
	OggVorbis_File vf;if(ov_fopen(argv[1],&vf))return 3;
	vorbis_info *info=ov_info(&vf,-1);int32_t header[2]={(int32_t)info->channels,(int32_t)info->rate};
	if(fwrite(header,sizeof header,1,stdout)!=1)return 4;
	float **pcm;long n;int bitstream;
	while((n=ov_read_float(&vf,&pcm,4096,&bitstream))>0)for(long i=0;i<n;i++)for(int c=0;c<info->channels;c++)if(fwrite(&pcm[c][i],4,1,stdout)!=1)return 4;
	ov_clear(&vf);return n<0?5:0;
}
