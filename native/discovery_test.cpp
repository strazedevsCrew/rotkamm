#include "wheel.hpp"
#include <chrono>
#include <cstdio>
// Exercises the actual Windows enumeration API. Never acquires a device or creates an effect.
int main() {
    using namespace rk;
    Discovery detection;
    using clock=std::chrono::steady_clock;
    double longest=0;
    int samples=0;
    bool ok=true;
    for(int cycle=0;cycle<3;cycle++){
        auto begin=clock::now();
        auto completed=begin;
        int seen=0;
        for(;;){
            Device device;
            auto last=clock::now();
            int state=detection.poll(device);
            const auto now=clock::now();
            double elapsed=std::chrono::duration<double,std::milli>(now-last).count();
            ++samples;
            longest=std::max(longest,elapsed);
            if(elapsed>16.67) {ok=false;break;}
            if(state<0){ok=false;break;}
            if(cycle==0)break; // withdraw while an actual enumeration is in flight
            if(state==1 && !seen++)completed=now;
            if(seen && now-completed>std::chrono::milliseconds(cycle==1?2300:150))break;
            if(now-begin>std::chrono::seconds(10)){ok=false;break;}
            Sleep(4);
        }
        auto before=clock::now();
        detection.pause();
        auto pause_ms=std::chrono::duration<double,std::milli>(clock::now()-before).count();
        if(pause_ms>16.67)ok=false;
        if(!ok)break;
    }
    detection.shutdown();
    std::printf("%s foreground search costs %.3f ms maximum across %d calls.\n",ok?"PASS":"FAIL",longest,samples);
    return ok?0:1;
}
