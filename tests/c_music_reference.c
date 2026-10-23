#include <stdio.h>
#include <stdlib.h>
#include "../reference/chocolate-doom/src/memio.h"
#include "../reference/chocolate-doom/src/mus2mid.h"
void *Z_Malloc(int size,int tag,void *user) { (void)tag; (void)user; void *p=malloc((size_t)size); if (!p) abort(); return p; }
void Z_Free(void *pointer) { free(pointer); }
int main(int argc,char **argv) {
	if (argc!=2) return 2; FILE *file=fopen(argv[1],"rb"); if (!file) return 2;
	fseek(file,0,SEEK_END); long size=ftell(file); rewind(file); if (size<0 || size>1000000) return 2;
	void *data=malloc((size_t)size); if (!data || fread(data,1,(size_t)size,file)!=(size_t)size) return 2; fclose(file);
	MEMFILE *input=mem_fopen_read(data,(size_t)size),*output=mem_fopen_write(); if (mus2mid(input,output)) return 1;
	void *result; size_t length; mem_get_buf(output,&result,&length); if (fwrite(result,1,length,stdout)!=length) return 2;
	mem_fclose(input); mem_fclose(output); free(data); return 0;
}
