/* c4 compiles and runs a program from memory */
#include <string.h>
#include <stdlib.h>
#include <stdio.h>
#include <unistd.h>
#include <fcntl.h>
static const char *P="int fib(int n){ if (n<2) return n; return fib(n-1)+fib(n-2); }\nint main(){ return fib(15); }\n";
static char heap[33000]; /* four blocks of 8K: it has to fit into 64K */ static int hp;
void*my_malloc(size_t n){void*p=heap+hp;hp+=(n+7)&~7;return p;}
int my_open(const char*a,int b){return 3;} int my_close(int f){return 0;}
int my_read(int f,char*b,int n){int l=strlen(P);memcpy(b,P,l);return l;}
int my_printf(const char*f,...){return 0;}
#define malloc my_malloc
#define open my_open
#define close my_close
#define read my_read
#define printf my_printf
#define free(x)
#define main c4main
#include "c4_32.c"
#undef main
int main(){char*a[]={"c4","x.c"};return c4main(2,a);}
