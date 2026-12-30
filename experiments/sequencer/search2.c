// SEQ as a real sequencer: 6 bits say what to do NOW, and are worked out again at every step. IR0-2 (F) stay for the ALU.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <stdint.h>
enum{ROM=1,RD=2,AO=4,WR=8,PL=16,PT=32,ML=64,MH=128,AL=256,CN=512};
#define CELL (ROM|ML|MH)
#define MAXS 64
// a state: what it turns on, what comes next, whether F must still be there after it
typedef struct{const char*n;int w;const char*nx;int hold;}St;
St S[MAXS]={
{"FETCH",ROM|ML|CN,"",0},{"RESET",0,"R2",0},{"R2",0,"FETCH",0},
{"opA",AO|AL,"FETCH",0},{"opN",ROM|AL,"FETCH",0},{"opM",RD|AL|CN,"FETCH",0},{"opC",RD|AL,"FETCH",0},
{"rmw",RD|AL,"stM",0},{"rmwD",RD|AL,"stP",0},{"stM",AO|WR|CN,"FETCH",0},{"stP",AO|WR|ML,"FETCH",0},
{"cOp",CELL,"opC",1},{"cRmw",CELL,"rmw",1},{"cRmwD",CELL,"rmwD",1},{"cSta",CELL,"stC",0},{"cLml",CELL,"lmlM",0},{"cLmlP",CELL,"lmlMp",0},
{"cStaI",CELL,"ptI",0},{"cStc",CELL,"wr1",0},{"cStc2",CELL,"wr2",0},{"cRet",CELL,"ret1",0},{"cCall",CELL,"call1",0},{"cLdm",CELL,"FETCH",0},
{"j1",ROM,"j2",1},{"j2",ROM|PT,"FETCH",0},{"js",ROM|PT,"FETCH",0},{"d1",RD,"d2",1},{"d2",RD|PT|CN,"FETCH",0},
{"lmlA",AO|ML,"FETCH",0},{"lmlAp",AO|ML,"lmhN",0},{"lmlN",ROM|ML,"FETCH",0},{"lmlNp",ROM|ML,"lmhN",0},{"lmlM",RD|ML,"FETCH",0},{"lmlMp",RD|ML,"lmhN",0},
{"lmhN",ROM|MH,"FETCH",0},{"lmhA",AO|MH,"FETCH",0},{"lmhM",RD|MH,"FETCH",0},{"lmp1",RD|MH,"lmlA",0},
{"wr1",ROM|WR|CN,"FETCH",0},{"blk",ROM|WR|CN,"blk",0},{"wr2",ROM|WR|CN,"wr1",0},{"call1",ROM|WR|CN,"call2",0},{"call2",ROM|WR|CN,"call3",0},
{"call3",ROM,"call4",0},{"call4",ROM|PL,"FETCH",0},{"ret1",RD|CN,"ret2",0},{"ret2",RD|PL|CN,"FETCH",0},
{"inm",RD|CN,"FETCH",0},{"stC",AO|WR,"FETCH",0},{"ptI",RD|ML,"stC",0},
#include "extra.h"
};
static int ns,nx[MAXS];static int NB=6;
static int st(const char*n){for(int i=0;i<ns;i++)if(!strcmp(S[i].n,n))return i;printf("no state %s\n",n);exit(1);}
// outside codes. full rows: entry state for each f. singles: entry, F does not matter (or is given)
typedef struct{const char*n;const char*s;int f;}En;
static En FR[]={{"op A","opA"},{"op #n","opN"},{"op M+","opM"},{"op cell","cOp"},{"opS cell","cRmw"},{"opS M+","rmw"},{"Jcc label","j1"},{"Jcc short","js"},{"DISP","d1"}};
#define NFR 9
static En SI[]={{"LML A","lmlA"},{"LML A,#p","lmlAp"},{"LMH A","lmhA"},{"STA M+","stM"},{"LMP","lmp1"},{"LML #n","lmlN"},{"LML #n,#p","lmlNp"},{"LMH #n","lmhN"},{"STI #n","wr1"},{"block","blk"},
{"STC #n","cStc"},{"STC #a,#b","cStc2"},{"INM","inm"},{"LML M+","lmlM"},{"LML M+,#p","lmlMp"},{"LMH M+","lmhM"},{"LML cell","cLml"},{"LML cell,#p","cLmlP"},{"LDM cell","cLdm"},{"STA cell","cSta"},{"STA (cell)","cStaI"},{"RET","cRet"},{"CALL","cCall"},
#include "extra_codes.h"
};
#define NSI (int)(sizeof SI/sizeof*SI)
static En RG[]={{"LDA r","opM",0},{"STA r","stM",-1},{"INC r","rmw",0},{"ADDS r","rmw",4},{"LML r,#p","lmlMp",-1},{"XOR n","opM",3},{"ADCS n","rmw",5},{"STC n,#n","wr1",-1},{"POP p","popD",1},{"STA (p)","ptI",-1},{"LML p","lmlM",-1}};
static int code[MAXS],who[64];      // state -> its bits, and back (-1)
static int ext[128];                // outside code: row*? >=0: full row index*8+f ; 1000+i: single ; -1 free
static int regs[16];
typedef struct{int mask,val;}Cube;
static int P3[12];
static int minimize(int n,const uint8_t*v,Cube*out){
  static int8_t ok[19683];static int msk[9][19683],val[9][19683];static char init[9];static int pr[19683];
  int N=P3[n],W=1<<n;int*ms=msk[n],*vl=val[n];
  if(!init[n]){init[n]=1;for(int c=0;c<N;c++){int m=0,x=0,t=c;for(int i=0;i<n;i++){int d=t%3;t/=3;if(d<2){m|=1<<i;if(d)x|=1<<i;}}ms[c]=m;vl[c]=x;}}
  for(int c=0;c<N;c++){if(ms[c]==W-1){ok[c]=v[vl[c]]?1:0;continue;}int t=c,p=1;while(t%3!=2){t/=3;p*=3;}ok[c]=ok[c-p]&&ok[c-2*p];}
  int np=0;for(int c=N-1;c>=0;c--)if(ok[c]){int t=c,p=1,prime=1;for(int i=0;i<n;i++,p*=3,t/=3){int d=t%3;if(d<2&&ok[c+(2-d)*p]){prime=0;break;}}if(prime)pr[np++]=c;}
  uint8_t unc[256];int left=0;for(int x=0;x<W;x++){unc[x]=v[x]==1;left+=unc[x];}
  int terms=0,cnt[256]={0},one[256];
  #define EACH(c,body) {int fm=(W-1)&~ms[c];int s=fm;while(1){int x=vl[c]|s;body;if(!s)break;s=(s-1)&fm;}}
  for(int i=0;i<np;i++)EACH(pr[i],if(unc[x]){cnt[x]++;one[x]=pr[i];})
  for(int x=0;x<W;x++)if(unc[x]&&cnt[x]==1){int c=one[x];if(out)out[terms]=(Cube){ms[c],vl[c]};terms++;EACH(c,if(unc[x]){unc[x]=0;left--;})}
  while(left){int best=0,bc=0,bl=99;for(int i=0;i<np;i++){int g=0;EACH(pr[i],g+=unc[x]);int l=__builtin_popcount(ms[pr[i]]);if(g>best||(g==best&&l<bl)){best=g;bc=pr[i];bl=l;}}
    if(out)out[terms]=(Cube){ms[bc],vl[bc]};terms++;EACH(bc,if(unc[x]){unc[x]=0;left--;})}
  return terms;}
static void entry(int c,int*s,int*f){     // c: the byte. s -1: free code
  if(c<128){int e=ext[c];if(e<0){*s=-1;*f=-1;return;}
    if(e>=1000){*s=st(SI[e-1000].s);*f=strcmp(SI[e-1000].n,"POP cell")?-1:1;return;}
    int r=e/8;*f=e%8;*s=st(FR[r].s);if(*f==1&&r==4)*s=st("cRmwD");if(*f==1&&r==5)*s=st("rmwD");return;}
  En*g=&RG[regs[(c>>4&7)|(c&8)]];*s=st(g->s);*f=g->f;}
static int es[256],ef[256];
static int terms[24];static Cube cub[24][64],cubd[24][64];static int nd[24],nt[24];
static int lowbit,shortbit,r0bit;
static int bitfor(const char**on,const char**off){    // a state bit that is one thing in these states and the other in those
  for(int b=0;b<NB;b++){int a=1,z=1;for(const char**p=on;*p;p++){int v=code[st(*p)]>>b&1;a&=v;z&=!v;}
    for(const char**p=off;*p;p++){int v=code[st(*p)]>>b&1;a&=!v;z&=v;}if(a||z)return b;}return-1;}
static int haz,hazn,hazf;
static double eval(int keep){
  int W=1<<NB;uint8_t v[256];int tot=0;
  static const int bit[9]={ROM,RD,AO,WR,PL,ML,MH,AL,CN};
  for(int o=0;o<9;o++){
    if(o==4){for(int x=0;x<W;x++){int i=who[x];if(i<0){v[x]=v[x|W]=2;continue;}v[x]=!!(S[i].w&PL);v[x|W]=!!(S[i].w&(PL|PT));if(S[i].w==0)v[x]=v[x|W]=0;}nt[o]=minimize(NB+1,v,keep?cub[o]:0);}
    else{for(int x=0;x<W;x++){int i=who[x];v[x]=i<0?2:(i==1||i==2)?((o==0||o==3||o==2)?0:o==1?1:2):!!(S[i].w&bit[o]);}static Cube rc[64];nt[o]=minimize(NB,v,o==1?rc:keep?cub[o]:0);if(o==1){if(keep)memcpy(cub[1],rc,sizeof rc);uint8_t on[64]={0};for(int x=0;x<64;x++)for(int i=0;i<nt[1];i++)if((x&rc[i].mask)==rc[i].val)on[x]=1;
      haz=hazn=hazf=0;static uint64_t seen[64];memset(seen,0,sizeof seen);
      for(int q=0;q<ns+256;q++){int a,b;if(q<ns){if(q<3)continue;a=code[q];b=code[nx[q]];}else{if(es[q-ns]<0)continue;a=code[0];b=code[es[q-ns]];}if(on[a]||on[b]||seen[a]>>b&1)continue;seen[a]|=1ULL<<b;hazn++;int d=a^b,bad=0;for(int m=d;m;m=(m-1)&d)if(on[a^m])bad=1;haz+=bad;if(bad&&q>=ns)hazf++;}}}
    nd[o]=0;terms[o]=nt[o];tot+=terms[o];}
  int F0=code[0],BL=code[st("blk")];
  for(int c=0;c<256;c++){}
  for(int b=0;b<NB;b++){
    for(int x=0;x<W;x++){int i=who[x];v[x]=i<0?2:i==0?0:code[nx[i]]>>b&1;}
    nt[9+b]=minimize(NB,v,keep?cub[9+b]:0);
    for(int c=0;c<256;c++)v[c]=es[c]<0?2:code[es[c]]>>b&1;
    nd[9+b]=minimize(8,v,keep?cubd[9+b]:0);
    int z=(F0>>b&1)&&!(BL>>b&1);
    terms[9+b]=nt[9+b]+nd[9+b]+z;tot+=terms[9+b];}
  for(int x=0;x<W;x++){int i=who[x];v[x]=i<0?2:i==0?0:S[i].hold==1?1:S[i].hold==2?0:2;}
  int h=minimize(NB,v,keep?cub[20]:0);nt[20]=h;
  for(int i=0;i<3;i++){for(int c=0;c<256;c++)v[c]=ef[c]<0?2:ef[c]>>i&1;nd[16+i]=minimize(8,v,keep?cubd[16+i]:0);terms[16+i]=nd[16+i]+h;tot+=terms[16+i];}
  double pen=0;
  if(BL&~F0)pen+=40*__builtin_popcount(BL&~F0);if(BL==F0)pen+=99;
  if(code[1]!=0)pen+=99;if(__builtin_popcount(code[2])!=1)pen+=30;
  static const char*lo[]={"j2","js","d2","ret2","call4",0},*pg[]={"j1","d1","ret1","call3",0},*sh[]={"js",0},*ns_[]={"j2","d2","ret2","call4",0},*rm[]={"rmw","rmwD","popD",0},*op[]={"opA","opN","opM","opC",0};
  lowbit=bitfor(lo,pg);shortbit=bitfor(sh,ns_);r0bit=bitfor(op,rm);
  lowbit=0;if(shortbit<0)pen+=25;if(r0bit<0)pen+=25;
  // which SEQ outputs fit the pins: sorted against 16 16 14 14 12 12 10 10 8 8
  int a[10]={0},n=0;for(int b=0;b<NB;b++)a[n++]=terms[9+b];for(int i=0;i<3;i++)a[n++]=terms[16+i];
  for(int i=0;i<n;i++)for(int j=i+1;j<n;j++)if(a[j]>a[i]){int t=a[i];a[i]=a[j];a[j]=t;}
  static const int cap[10]={16,16,14,14,12,12,10,10,8,8};double over=0;for(int i=0;i<n;i++)if(a[i]>cap[i])over+=a[i]-cap[i];
  return tot+pen+6*over+6*haz+3*hazf;}
static void ents(void){for(int c=0;c<256;c++)entry(c,&es[c],&ef[c]);}
static double rnd(void){return rand()/(RAND_MAX+1.0);}
static int isfull(int r){return ext[r*8]>=0&&ext[r*8]<1000;}
static void show(double e){int t=0;static const char*TN[]={"ROM_OE","RD","A_OE","WR","PC_LD","MARL_LD","MARH_LD","A_LD","MAR_CNT"};
  printf("cost %.1f  states %d\n CTL:",e,ns);for(int i=0;i<9;i++){printf(" %s %d",TN[i],terms[i]);t+=terms[i];}printf("  = %d\n SEQ:",t);t=0;
  for(int b=0;b<NB;b++){printf(" S%d %d",b,terms[9+b]);t+=terms[9+b];}for(int i=0;i<3;i++){printf(" F%d %d",i,terms[16+i]);t+=terms[16+i];}printf("  = %d   low=S%d short=S%d r0=S%d\n",t,lowbit,shortbit,r0bit);
  for(int r=0;r<16;r++){printf("  %X%c ",r>>1,r&1?'8':'0');if(isfull(r))printf("%s",FR[ext[r*8]/8].n);else for(int f=0;f<8;f++)printf("[%s] ",ext[r*8+f]<0?"-":SI[ext[r*8+f]-1000].n);puts("");}
  for(int r=0;r<8;r++)printf("  %X0-%X7 %-10s  %X8-%XF %s\n",8+r,8+r,RG[regs[r]].n,8+r,8+r,RG[regs[r+8]].n);printf(" RD could flicker in %d of %d changes, %d of them out of a FETCH\n",haz,hazn,hazf);}
int main(int ac,char**av){P3[0]=1;for(int i=1;i<12;i++)P3[i]=P3[i-1]*3;srand(atoi(av[1]));int iters=atoi(av[2]);
  while(S[ns].n)ns++;for(int i=0;i<ns;i++)nx[i]=i?st(S[i].nx):0;
  memset(who,-1,sizeof who);int p[64];for(int i=0;i<64;i++)p[i]=i;for(int i=63;i>1;i--){int j=1+rand()%i;int t=p[i];p[i]=p[j];p[j]=t;}
  // RESET is 0
  {int n=1;for(int i=0;i<ns;i++){code[i]=i==1?0:p[n++];who[code[i]]=i;}}
  int q[16];for(int i=0;i<16;i++)q[i]=i;for(int i=15;i>0;i--){int j=rand()%(i+1);int t=q[i];q[i]=q[j];q[j]=t;}
  memset(ext,-1,sizeof ext);for(int i=0;i<NFR;i++)for(int f=0;f<8;f++)ext[q[i]*8+f]=i*8+f;
  int k=0;for(int i=NFR;i<16&&k<NSI;i++)for(int f=0;f<8&&k<NSI;f++)ext[q[i]*8+f]=1000+k++;
  for(int i=0;i<5;i++)regs[i]=regs[i+8]=i;for(int i=0;i<3;i++){regs[5+i]=5+i;regs[13+i]=8+i;}
  int tidy=ac>4;
  if(tidy){memset(ext,-1,sizeof ext);for(int i=0;i<NFR;i++)for(int f=0;f<8;f++)ext[i*8+f]=i*8+f;
    static const char*T[7][8]={{"LML A","LML #n","LML M+","LML cell","LML A,#p","LML #n,#p","LML M+,#p","LML cell,#p"},
      {"LMH A","LMH #n","LMH M+","LDM cell","LMP",0,0,0},{"STA M+","STI #n","INM","STA cell",0,"block",0,"STA (cell)"},{"STC #n","STC #a,#b","CALL","RET","POP cell",0,0,0},{0},{0},{0}};
    for(int r=0;r<7;r++)for(int f=0;f<8;f++)if(T[r][f]){int i=0;while(strcmp(SI[i].n,T[r][f]))i++;ext[72+r*8+f]=1000+i;}
    }
  ents();
  double e=eval(0),be=e;static int bc[64],bx[128],br[16];memcpy(bc,code,sizeof bc);memcpy(bx,ext,sizeof bx);memcpy(br,regs,sizeof br);
  for(int it=0;it<iters;it++){double Tm=6.0*pow(0.05,(double)it/iters);double z=rnd();if(tidy&&z>=.78)z=0;if(tidy&&z>=.6)z=.75;
    if(z<0.6){int a=1+rand()%63,b=1+rand()%63;int x=who[a],y=who[b];if(x<0&&y<0||a==b)continue;
      if(rnd()<.15){ // swap whole bit columns of every state but keep RESET at 0
      }
      who[a]=y;who[b]=x;if(x>=0)code[x]=b;if(y>=0)code[y]=a;
      double v=eval(0);if(v<=e||rnd()<exp((e-v)/Tm))e=v;else{who[a]=x;who[b]=y;if(x>=0)code[x]=a;if(y>=0)code[y]=b;}}
    else{int sx[128],sr[16];memcpy(sx,ext,sizeof sx);memcpy(sr,regs,sizeof sr);
      if(z<0.7){int a=rand()%16,b=rand()%16;for(int f=0;f<8;f++){int t=ext[a*8+f];ext[a*8+f]=ext[b*8+f];ext[b*8+f]=t;}}
      else if(z<0.78){int a=5+rand()%3,b=5+rand()%3;if(regs[a]>4&&regs[b]>4&&rand()%2){int t=regs[a+8];regs[a+8]=regs[b+8];regs[b+8]=t;}else{int t=regs[a];regs[a]=regs[b];regs[b]=t;t=regs[a+8];regs[a+8]=regs[b+8];regs[b+8]=t;}}
      else{int a=rand()%128,b=rand()%128;if(isfull(a/8)||isfull(b/8)||(ext[a]<0&&ext[b]<0))continue;int t=ext[a];ext[a]=ext[b];ext[b]=t;}
      ents();double v=eval(0);if(v<=e||rnd()<exp((e-v)/Tm))e=v;else{memcpy(ext,sx,sizeof sx);memcpy(regs,sr,sizeof sr);ents();}}
    if(e<be){be=e;memcpy(bc,code,sizeof bc);memcpy(bx,ext,sizeof bx);memcpy(br,regs,sizeof br);}}
  memcpy(code,bc,sizeof bc);memcpy(ext,bx,sizeof bx);memcpy(regs,br,sizeof br);memset(who,-1,sizeof who);for(int i=0;i<ns;i++)who[code[i]]=i;ents();show(eval(1));
  if(ac>3){FILE*f=fopen(av[3],"w");fprintf(f,"{\"states\":{");for(int i=0;i<ns;i++)fprintf(f,"%s\"%s\":[%d,%d,\"%s\"]",i?",":"",S[i].n,code[i],S[i].w,S[i].nx);
    fprintf(f,"},\"low\":%d,\"short\":%d,\"r0\":%d,\n\"codes\":[",lowbit,shortbit,r0bit);
    for(int c=0;c<256;c++){const char*n=c>=128?RG[regs[(c>>4&7)|(c&8)]].n:ext[c]<0?"-":ext[c]>=1000?SI[ext[c]-1000].n:FR[ext[c]/8].n;fprintf(f,"%s[\"%s\",\"%s\",%d]",c?",":"",n,es[c]<0?"-":S[es[c]].n,ef[c]);}
    fprintf(f,"],\n\"cubes\":{");for(int o=0;o<21;o++){if(o==15||o==19)continue;fprintf(f,"%s\"%d\":[[",o?",":"",o);for(int i=0;i<nt[o];i++)fprintf(f,"%s[%d,%d]",i?",":"",cub[o][i].mask,cub[o][i].val);fprintf(f,"],[");for(int i=0;i<nd[o];i++)fprintf(f,"%s[%d,%d]",i?",":"",cubd[o][i].mask,cubd[o][i].val);fprintf(f,"]]");}
    fprintf(f,"}}\n");fclose(f);}
}
