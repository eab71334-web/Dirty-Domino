// Exports the motion-capture library (BVH, retargeted by Sabak's own retargeter) onto the cafe rig
// as one glTF with all the clips:  animexport OUT.glb clip1.bvh clip2.bvh ...
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <sstream>
#include "app.h"
#include "model.h"
#include "platform_egl.h"
int main(int argc,char** argv){
  if(argc<3){std::puts("animexport OUT.glb a.bvh b.bvh ...");return 1;}
  if(!eglHeadlessInit()){std::puts("no GL context");return 1;}
  {const char* ad=getenv("SABAK_ASSETS");sk::g_assetDir=ad?ad:"../../assets";}
  sk::Renderer r;if(!r.init(256,256)){std::puts("renderer init failed");return 1;}
  if(!sk::humanAvailable()){std::puts("human.bin missing");return 1;}
  sk::CharDef d;d.name="anims";d.human=true;d.hiRig=false;d.height=1.74f;d.hair=0;d.layers=0;
  sk::Model m;if(!sk::buildCharacter(r,d,m)){std::puts("build failed");return 2;}
  int total=0;
  for(int i=2;i<argc;i++){
    std::string a=argv[i];
    if(a.size()>5&&a.substr(a.size()-5)==".anim"){std::ifstream f(a);std::stringstream ss;ss<<f.rdbuf();std::string err;
      // a script file may hold several clips; each starts with a "clip" line
      std::string src=ss.str(),cur;std::istringstream in(src);std::string line;int made=0;
      auto flush=[&](){if(cur.empty())return;int ci=m.clipFromScript(cur,&err);if(ci<0)std::printf("script error in %s: %s\n",a.c_str(),err.c_str());else made++;cur.clear();};
      while(std::getline(in,line)){if(line.rfind("clip ",0)==0)flush();cur+=line+"\n";}flush();
      std::printf("%s: %d scripted clips\n",a.c_str(),made);total+=made;continue;}
    sk::Model src;if(!sk::loadModel(r,argv[i],1.74f,src)){std::printf("cannot load %s\n",argv[i]);continue;}
    int mapped=0;int n=m.retargetFrom(src,mapped);std::printf("%s: %d bones mapped, %d clips\n",argv[i],mapped,n);total+=n;
    // name the new clip after the file
    if(n>0&&!m.clips.empty()){std::string base=std::filesystem::path(argv[i]).stem().string();m.clips.back().name=base;if(!m.rawData.empty())m.rawData.back().name=base;}}
  for(size_t i=0;i<m.anims.size();i++)std::printf(" anim %zu %s dur=%.2f ch=%zu\n",i,m.anims[i].name.c_str(),m.anims[i].dur,m.anims[i].ch.size());
  std::string err;if(!sk::exportGlb(m,argv[1],err)){std::printf("export failed: %s\n",err.c_str());return 3;}
  std::printf("wrote %s (%d clips)\n",argv[1],total);return 0;}
