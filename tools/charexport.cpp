// Headless character factory: smart-randomizes characters (coherent age / skin / hair, no monsters),
// builds them with the human body + morph targets, and exports glTF + a JSON preset for each.
//   charexport OUTDIR N [seed]
#include <cstdio>
#include <cstdlib>
#include <algorithm>
#include <filesystem>
#include "app.h"
#include "model.h"
#include "platform_egl.h"
static const unsigned SKIN_P[12]={0xf1c8a5,0xe0ac82,0xc68863,0xa8714c,0x8a5a3a,0x6b4128,0x4a2c1b,0xffe0cc,0xd9a07a,0xb07a52,0x7a4a2e,0x3b2417};
static const unsigned HAIR_P[12]={0x1c1410,0x3a2418,0x6b4423,0xa0682d,0xd2a05a,0xf0d9a0,0x8e8e93,0xffffff,0xc0392b,0x3498db,0x9b59b6,0xe84393};
static const unsigned GEN_P[12]={0xffffff,0x1c1c1c,0x8e8e93,0xc0392b,0xe67e22,0xf1c40f,0x2ecc71,0x1abc9c,0x3498db,0x3b6fb6,0x9b59b6,0xe84393};
static unsigned seed=1;
static float rnd(){seed=seed*1664525u+1013904223u;return (seed>>8&0xffff)/65535.f;}
static float nrm(float mu,float sd,float lo,float hi){float s=(rnd()+rnd()+rnd()-1.5f)*2.f;return std::min(hi,std::max(lo,mu+s*sd));}
int main(int argc,char** argv){
  std::string out=argc>1?argv[1]:"out";int n=argc>2?atoi(argv[2]):4;seed=argc>3?(unsigned)atoi(argv[3]):7;int first=argc>4?atoi(argv[4]):1;
  if(!eglHeadlessInit()){std::puts("no GL context");return 1;}
  {const char* ad=getenv("SABAK_ASSETS");sk::g_assetDir=ad?ad:"../../assets";}
  sk::Renderer r;if(!r.init(256,256)){std::puts("renderer init failed");return 1;}
  if(!sk::humanAvailable()){std::puts("human.bin missing");return 1;}
  std::filesystem::create_directories(out);int ok=0;
  for(int i=0;i<n;i++){
    sk::CharDef d;char nm[32];std::snprintf(nm,sizeof nm,"%s_%02d",getenv("FOOTBALL")?"fb":"cafe",i+first);d.name=nm;d.human=true;d.hiRig=false;
    // a regular at an old Libyan cafe: adult men, mostly 28-70, wheat / olive / brown skin
    float age=rnd();age=age<0.25f?0.30f+rnd()*0.12f:age<0.7f?0.42f+rnd()*0.2f:0.64f+rnd()*0.3f;
    const bool fb=getenv("FOOTBALL")!=nullptr;if(fb)age=0.26f+rnd()*0.14f;   // footballers: young adults
    d.hv[0]=nrm(0.92f,0.05f,0.8f,1.f);d.hv[1]=age;d.hv[2]=nrm(0.5f,0.2f,0.2f,0.9f);d.hv[3]=nrm(0.55f,0.2f,0.15f,0.9f);
    d.hv[5]=0.1f+0.2f*rnd();d.hv[6]=0.04f;d.hv[7]=0.7f;
    for(int k=8;k<32;k++)d.hv[k]=nrm(0.5f,0.16f,0.2f,0.8f);for(int k=32;k<40;k++)d.hv[k]=nrm(0.5f,0.12f,0.25f,0.75f);
    for(int k=0;k<48;k++)d.xs[k]=nrm(0.5f,0.10f,0.3f,0.7f);
    d.height=nrm(1.74f,0.07f,1.60f,1.92f);d.build=d.hv[3];d.muscle=d.hv[2];d.head=nrm(0.5f,0.1f,0.3f,0.7f);d.shoulder=nrm(0.6f,0.12f,0.35f,0.85f);
    static const int tone[6]={1,2,8,9,3,10};d.col[0]=SKIN_P[tone[(int)(rnd()*5.99f)]];
    d.col[1]=age>0.72f?(rnd()<0.6f?HAIR_P[6]:HAIR_P[7]):HAIR_P[rnd()<0.7f?0:1];
    int st[5]={1,1,5,3,age>0.78f?0:1};d.hair=st[(int)(rnd()*4.99f)];
    d.outfit=0;static const int shirt[7]={0,2,8,9,3,1,6};d.col[2]=GEN_P[shirt[(int)(rnd()*6.99f)]];d.col[3]=GEN_P[rnd()<0.5f?1:2];d.col[4]=GEN_P[1];
    d.skinP[0]=rnd()*0.15f;d.skinP[1]=std::max(0.f,(age-0.4f)*1.5f);d.skinP[2]=d.hair!=0?0.1f+rnd()*0.5f:0.f;d.skinP[3]=rnd()*0.4f;d.skinP[5]=rnd()<0.4f?0.2f+rnd()*0.4f:0.f;d.skinP[6]=0.35f+rnd()*0.3f;
    static const int jk[6]={1,2,9,0,4,8};static const int hatc[6]={0,1,2,9,0,8};
    if(fb){d.muscle=nrm(0.72f,0.08f,0.55f,0.9f);d.build=nrm(0.38f,0.08f,0.25f,0.5f);d.height=nrm(1.80f,0.06f,1.68f,1.94f);d.hair=(rnd()<0.2f)?0:1;d.col[1]=HAIR_P[rnd()<0.8f?0:1];d.col[2]=GEN_P[3];d.col[3]=GEN_P[1];d.col[4]=GEN_P[1];}
    d.layers=fb?0:((rnd()<0.35f?1:0)|(rnd()<0.5f?2:0)|(rnd()<0.2f?4:0)|(rnd()<0.12f?8:0));d.col[5]=GEN_P[jk[(int)(rnd()*5.99f)]];d.col[6]=GEN_P[hatc[(int)(rnd()*5.99f)]];
    sk::Model m;if(!sk::buildCharacter(r,d,m)){std::printf("build failed %d\n",i);continue;}
    std::string err,p=out+"/"+d.name+".glb";if(!sk::exportGlb(m,p,err)){std::printf("export failed %s: %s\n",p.c_str(),err.c_str());continue;}
    d.saveJson(out+"/"+d.name+".json");
    std::printf("ok %s age=%.2f height=%.2f hair=%d layers=%d\n",d.name.c_str(),age,d.height,d.hair,d.layers);ok++;}
  return ok==n?0:2;}
