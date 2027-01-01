#include "wheel.hpp"
#include <cassert>
#include <cstdio>
int main() {
    using namespace rk;
    assert(priority(0x346e,0x0005,DI8DEVTYPE_JOYSTICK,L"R3 Racing Wheel and Pedals")>200);
    assert(priority(0x346e,0x0015,DI8DEVTYPE_DRIVING,L"MOZA R3")>200);
    assert(priority(0x346e,0x0005,DI8DEVTYPE_DRIVING,L"MOZA Virtual Device")==0);
    assert(priority(0x346e,0x0024,DI8DEVTYPE_DRIVING,L"MOZA SR-P Pedals")==0);
    assert(priority(0x045e,0x02fe,DI8DEVTYPE_GAMEPAD,L"Xbox Wireless Controller")==0);
    assert(axis(-1000,0,65535)==-65535 && axis(65535,0,65535)==65535);
    assert(axis(0,-32768,32767)==1 && axis(0,-1024,1024)==0);
    assert(bound_force(-77777)==-3200 && bound_force(0)==0 && bound_force(3500)==3200);
    std::array<LONG,8> lo{},hi{};hi.fill(65535);
    Report r;r.mask=0xff;r.code=1;r.vid=0x346e;r.pid=5;r.force=1;r.name=L"R3 Racing Wheel and Pedals";
    DIJOYSTATE2 v{};v.lX=32767;v.lY=65535;v.lZ=16535;v.rgdwPOV[0]=27000;
    for(int i:{0,31,32,63,64,127})v.rgbButtons[i]=0x80;
    r.read(v,lo,hi);
    assert(r.axes[0]==-1 && r.axes[1]==65535 && r.axes[2]==-32465);
    assert(r.buttons[0]==2147483649u && r.buttons[1]==2147483649u && r.buttons[2]==1 && r.buttons[3]==2147483648u);
    assert(r.pov==27000);
    auto s=r.encode();
    assert(std::count(s.begin(),s.end(),L'|')==18);
    Wheel wi;
    assert(wi.sample(nullptr,3,2000).code==2);
    assert(wi.sample(nullptr,0,0).code==0);
    puts("PASS native wheel, device selection, limits, pedals, 128 buttons, POV, inactive FFB.");
    return 0;
}
