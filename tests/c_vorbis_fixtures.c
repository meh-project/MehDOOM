#include <vorbis/vorbisenc.h>
#include <vorbis/vorbisfile.h>
#include <stdio.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>
int main(int argc,char **argv) {
 if(argc!=5) return 2;
 int ch=atoi(argv[2]),rate=atoi(argv[3]),silent=atoi(argv[4]);
 vorbis_info vi;vorbis_info_init(&vi); if(vorbis_encode_init_vbr(&vi,ch,rate,.35))return 3;
 vorbis_comment vc;vorbis_comment_init(&vc);vorbis_comment_add_tag(&vc,"ENCODER","MehDOOM fixture generator; CC0 generated waveform");
 if(silent==2){char *text=calloc(70001,1);memset(text,'a',70000);vorbis_comment_add_tag(&vc,"CONTINUATION",text);free(text);}
 vorbis_dsp_state vd;vorbis_block vb;vorbis_analysis_init(&vd,&vi);vorbis_block_init(&vd,&vb);
 ogg_stream_state os;ogg_stream_init(&os,42);ogg_packet a,b,c;vorbis_analysis_headerout(&vd,&vc,&a,&b,&c);ogg_stream_packetin(&os,&a);ogg_stream_packetin(&os,&b);ogg_stream_packetin(&os,&c);
 FILE *out=fopen(argv[1],"wb");ogg_page page;while(ogg_stream_flush(&os,&page)){fwrite(page.header,1,page.header_len,out);fwrite(page.body,1,page.body_len,out);}
 int frames=rate/3+17;float **pcm=vorbis_analysis_buffer(&vd,frames);
 for(int i=0;i<frames;i++)for(int c=0;c<ch;c++)pcm[c][i]=silent==1?0:.23*sin(2*M_PI*(c?731:431)*i/rate)+(i==frames/3?.4:0);
 vorbis_analysis_wrote(&vd,frames);vorbis_analysis_wrote(&vd,0);
 while(vorbis_analysis_blockout(&vd,&vb)==1){vorbis_analysis(&vb,NULL);vorbis_bitrate_addblock(&vb);ogg_packet p;while(vorbis_bitrate_flushpacket(&vd,&p)){ogg_stream_packetin(&os,&p);while(ogg_stream_pageout(&os,&page)){fwrite(page.header,1,page.header_len,out);fwrite(page.body,1,page.body_len,out);}}}
 fclose(out);ogg_stream_clear(&os);vorbis_block_clear(&vb);vorbis_dsp_clear(&vd);vorbis_comment_clear(&vc);vorbis_info_clear(&vi);
 return 0;
}
