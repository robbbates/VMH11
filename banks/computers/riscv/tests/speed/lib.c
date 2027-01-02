typedef unsigned u;typedef unsigned long z;
void*memcpy(void*d,const void*s,z n){char*a=d;const char*b=s;while(n--)*a++=*b++;return d;}
void*memmove(void*d,const void*s,z n){char*a=d;const char*b=s;if(a<b)while(n--)*a++=*b++;else while(n--)a[n]=b[n];return d;}
void*memset(void*d,int c,z n){char*a=d;while(n--)*a++=c;return d;}
int memcmp(const void*x,const void*y,z n){const unsigned char*a=x,*b=y;for(;n--;a++,b++)if(*a!=*b)return *a-*b;return 0;}
z strlen(const char*s){const char*p=s;while(*p)p++;return p-s;}
char*strchr(const char*s,int c){for(;;s++){if(*s==(char)c)return(char*)s;if(!*s)return 0;}}
int abs(int x){return x<0?-x:x;} long labs(long x){return x<0?-x:x;}
void __assert_fail(const char*a,const char*b,int c,const char*d){__asm__ volatile("li a0,-99\n ebreak");for(;;);}
void exit(int x){__asm__ volatile("mv a0,%0\n ebreak"::"r"(x));for(;;);}
u __mulsi3(u a,u b){u r=0;while(a){if(a&1)r+=b;a>>=1;b<<=1;}return r;}
u __udivsi3(u n,u d){u q=0,r=0;for(int i=31;i>=0;i--){r=r<<1|(n>>i&1);if(r>=d){r-=d;q|=1u<<i;}}return q;}
u __umodsi3(u n,u d){u r=0;for(int i=31;i>=0;i--){r=r<<1|(n>>i&1);if(r>=d)r-=d;}return r;}
int __divsi3(int a,int b){u q=__udivsi3(a<0?-a:a,b<0?-b:b);return(a^b)<0?-q:q;}
int __modsi3(int a,int b){u q=__umodsi3(a<0?-a:a,b<0?-b:b);return a<0?-q:q;}
int setjmp(void*b){return 0;} int _setjmp(void*b){return 0;} void longjmp(void*b,int v){exit(-98);}
