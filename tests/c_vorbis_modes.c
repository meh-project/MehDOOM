// CC0 synthetic Vorbis packets exercising legacy floor and residue modes.
#include <ogg/ogg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static void w(oggpack_buffer *b,unsigned long v,int n){oggpack_write(b,v,n);}
static void signature(oggpack_buffer *b,int kind){w(b,kind,8);const char *s="vorbis";while(*s)w(b,*s++,8);}
static void packet(FILE *f,ogg_stream_state *s,oggpack_buffer *b,int bos,int eos,int granule,int number){
 ogg_packet p={0};p.packet=oggpack_get_buffer(b);p.bytes=oggpack_bytes(b);p.b_o_s=bos;p.e_o_s=eos;p.granulepos=granule;p.packetno=number;ogg_stream_packetin(s,&p);ogg_page page;
 while(granule!=-1 && ogg_stream_flush(s,&page)){fwrite(page.header,1,page.header_len,f);fwrite(page.body,1,page.body_len,f);}oggpack_reset(b);
}
int main(int argc,char **argv){
 if(argc<4 || argc>6)return 2;int floor=atoi(argv[2]),residue=atoi(argv[3]),order=argc>=5?atoi(argv[4]):1,leading=argc==6?atoi(argv[5]):0;FILE *f=fopen(argv[1],"wb");if(!f)return 3;
 oggpack_buffer b;oggpack_writeinit(&b);ogg_stream_state s;ogg_stream_init(&s,123);
 signature(&b,1);w(&b,0,32);w(&b,1,8);w(&b,8000,32);for(int i=0;i<3;i++)w(&b,0,32);w(&b,0x66,8);w(&b,1,8);packet(f,&s,&b,1,0,0,0);
 signature(&b,3);w(&b,0,32);w(&b,0,32);w(&b,1,8);packet(f,&s,&b,0,0,0,1);
 signature(&b,5);w(&b,0,8); // one single-entry vector book
 w(&b,0x564342,24);w(&b,1,16);w(&b,1,24);w(&b,0,1);w(&b,0,1);w(&b,0,5);
 w(&b,2,4);w(&b,(768UL<<21)|1048576,32);w(&b,0,32);w(&b,0,4);w(&b,0,1);w(&b,0,1);
 w(&b,0,6);w(&b,0,16);w(&b,0,6);w(&b,floor,16);
 if(!floor){w(&b,order,8);w(&b,8000,16);w(&b,32,16);w(&b,6,6);w(&b,60,8);w(&b,0,4);w(&b,0,8);}
 else {w(&b,0,5);w(&b,0,2);w(&b,5,4);}
 w(&b,0,6);w(&b,residue,16);w(&b,0,24);w(&b,32,24);w(&b,31,24);w(&b,0,6);w(&b,0,8);w(&b,1,3);w(&b,0,1);w(&b,0,8);
 w(&b,0,6);w(&b,0,16);w(&b,0,1);w(&b,0,1);w(&b,0,2);w(&b,0,8);w(&b,0,8);w(&b,0,8);
 w(&b,0,6);w(&b,0,1);w(&b,0,16);w(&b,0,16);w(&b,0,8);w(&b,1,1);packet(f,&s,&b,0,0,0,2);
 for(int i=0;i<5;i++){w(&b,0,1);if(!floor){w(&b,45,6);w(&b,0,1);for(int j=0;j<order;j++)w(&b,0,1);}else{w(&b,1,1);w(&b,220,8);w(&b,210,8);}w(&b,0,1);for(int j=0;j<32;j++)w(&b,0,1);packet(f,&s,&b,0,i==4,i==0 && leading?-1:(i==4?115:i*32)-leading,i+3);}
 fclose(f);oggpack_writeclear(&b);ogg_stream_clear(&s);return 0;
}
