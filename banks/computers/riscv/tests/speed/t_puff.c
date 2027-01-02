#include "zlib/contrib/puff/puff.h"
#include "gz.h"
int main(){static unsigned char o[20000];unsigned long d=sizeof o,s=sizeof gz;return puff(o,&d,gz,&s)?-1:(int)d;}
