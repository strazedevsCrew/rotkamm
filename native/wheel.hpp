// ROTKAMM | foreground DirectInput wheel interface. Windows x64 only.
#pragma once
#define DIRECTINPUT_VERSION 0x0800
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <dinput.h>
#include <algorithm>
#include <array>
#include <string>
#include <cwctype>
#include <cstdint>
#include <cmath>
#include <process.h>
#include <atomic>
#include <utility>
#include <vector>

namespace rk {
struct Device {
    GUID id{};
    unsigned vid=0,pid=0;
    int score=0;
    std::wstring name;
};
inline int priority(unsigned vid,unsigned pid,unsigned type,const std::wstring &name) {
    std::wstring s=name;
    for (auto &c:s) c=static_cast<wchar_t>(std::towlower(c));
    auto has=[&s](const wchar_t *part){return s.find(part)!=std::wstring::npos;};
    if (has(L"virtual") || has(L"shifter") || has(L"handbrake") || has(L"dashboard")) return 0;
    const bool steering=has(L"wheel")||has(L"lenkrad")||has(L"steering")||has(L"base");
    if (!steering && (has(L"pedal")||has(L"rudder"))) return 0;
    if (vid==0x346e && (pid==5||pid==0x15||has(L"r3"))) return 300;
    if (vid==0x346e && steering) return 221;
    if (type==DI8DEVTYPE_DRIVING) return 150;
    if (has(L"racing wheel")||has(L"wheel base")||has(L"lenkrad")||has(L"steering wheel")) return 130;
    return 0;
}
inline BOOL CALLBACK choose(const DIDEVICEINSTANCEW *desc,void *arg) {
    Device &best=*static_cast<Device *>(arg);
    unsigned vid=LOWORD(desc->guidProduct.Data1),pid=HIWORD(desc->guidProduct.Data1);
    const auto name=std::wstring(desc->tszProductName);
    int score=priority(vid,pid,GET_DIDEVICE_TYPE(desc->dwDevType),name);
    if(score>best.score) {
        best={desc->guidInstance,vid,pid,score,name};
        for(auto &c:best.name) if(c==L'|'||c<32)c=L' ';
        if(best.name.size()>94) best.name.resize(94);
    }
    return DIENUM_CONTINUE;
}
// Only the discovery thread walks the complete DirectInput device list. On some
// systems EnumDevices blocks for several hundred milliseconds, even on an empty
// list. Keep the report path independent and never hand a COM pointer across
// threads. The render loop only reads a finished copy of the device descriptor.
class Discovery {
    HANDLE thread=nullptr,wake=nullptr;
    SRWLOCK lock=SRWLOCK_INIT;
    std::atomic<uint64_t> request{0}; // odd: active, even: suspended
    std::atomic<bool> closing{false};
    uint64_t completed=0;
    int result=0;
    Device selected;
    static unsigned __stdcall run(void *self) {
        static_cast<Discovery*>(self)->loop();
        return 0;
    }
    // Read HID list membership, never input data. Device additions/removals
    // cause a new full scan. An unchanged machine doesn't repeatedly pay for it.
    static bool attached(std::vector<uintptr_t>& ids) {
        UINT slots=0;
        if(GetRawInputDeviceList(nullptr,&slots,sizeof(RAWINPUTDEVICELIST))==UINT(-1))return false;
        std::vector<RAWINPUTDEVICELIST> list(slots+8);
        slots=static_cast<UINT>(list.size());
        const UINT got=GetRawInputDeviceList(list.data(),&slots,sizeof(RAWINPUTDEVICELIST));
        if(got==UINT(-1))return false;
        for(UINT i=0;i<got;i++)
            if(list[i].dwType==RIM_TYPEHID)ids.push_back(reinterpret_cast<uintptr_t>(list[i].hDevice));
        std::sort(ids.begin(),ids.end());
        return true;
    }
    static int enumerate(Device &device) {
        IDirectInput8W *source=nullptr;
        if(FAILED(DirectInput8Create(GetModuleHandleW(nullptr),DIRECTINPUT_VERSION,IID_IDirectInput8W,reinterpret_cast<void**>(&source),nullptr)))return -1;
        const HRESULT hr=source->EnumDevices(DI8DEVCLASS_GAMECTRL,choose,&device,DIEDFL_ATTACHEDONLY);
        source->Release();
        return SUCCEEDED(hr)?1:-1;
    }
    void loop() {
        DWORD delay=INFINITE;
        uint64_t previous=0;
        std::vector<uintptr_t> last;
        bool verify_plug=false;
        while(WaitForSingleObject(wake,delay)!=WAIT_FAILED){
            if(closing.load())break;
            const uint64_t key=request.load();
            if(!(key&1)){delay=INFINITE;continue;}
            std::vector<uintptr_t> current;
            const bool known=attached(current);
            delay=known?1100:9000;
            const bool changed=known && last!=current;
            if(known && key==previous && !changed && !verify_plug)continue;
            // Windows can expose a HID path slightly before its driver is ready.
            verify_plug=key==previous && changed;
            last.swap(current);
            previous=key;
            Device found;
            int code=enumerate(found);
            if(code<0){previous=0;delay=4800;}
            if(key!=request.load() || closing.load())continue;
            AcquireSRWLockExclusive(&lock);
            selected=std::move(found);
            result=code;
            completed=key;
            ReleaseSRWLockExclusive(&lock);
        }
    }
public:
    int poll(Device &device) {
        auto key=request.load();
        if(!(key&1)){
            if(!wake)wake=CreateEventW(nullptr,FALSE,FALSE,nullptr);
            if(!wake)return -1;
            if(!thread){
                thread=reinterpret_cast<HANDLE>(_beginthreadex(nullptr,0,run,this,0,nullptr));
                if(!thread)return -1;
                SetThreadPriority(thread,THREAD_PRIORITY_BELOW_NORMAL);
            }
            request.store(++key);
            SetEvent(wake);
        }
        // Never block a frame, including on another thread's startup or rescan.
        if(!TryAcquireSRWLockShared(&lock))return 0;
        const int state=completed==key?result:0;
        if(state==1 && selected.score)device=selected;
        ReleaseSRWLockShared(&lock);
        return state;
    }
    void pause(){
        const auto key=request.load();
        if(key&1){request.store(key+1);SetEvent(wake);}
    }
    // Called only during extension teardown, before the DLL is unloaded.
    void shutdown(){
        if(thread){
            closing.store(true);
            SetEvent(wake);
            WaitForSingleObject(thread,INFINITE);
            CloseHandle(thread);thread=nullptr;
        }
        if(wake){CloseHandle(wake);wake=nullptr;}
    }
};
inline int axis(LONG raw,LONG lo,LONG hi) {
    if (hi<=lo) return 0;
    double v=(static_cast<double>(raw)-lo)/(static_cast<double>(hi)-lo);
    return int(std::lround(65535.0*std::clamp(2.0*v-1.0,-1.,1.)));
}
inline LONG bound_force(int64_t f) {return static_cast<LONG>(std::clamp<int64_t>(f,-3200,3200));}
struct Report {
    int code=0;
    unsigned vid=0,pid=0,mask=0;
    int force=0,pov=-1;
    std::array<uint32_t,4> buttons{};
    std::array<int,8> axes{};
    std::wstring name;
    void read(const DIJOYSTATE2 &v,const std::array<LONG,8> &low,const std::array<LONG,8> &high) {
        const LONG data[8]={v.lX,v.lY,v.lZ,v.lRx,v.lRy,v.lRz,v.rglSlider[0],v.rglSlider[1]};
        for(int i=0;i<8;i++) if(mask&(1u<<i)) axes[i]=axis(data[i],low[i],high[i]);
        for(unsigned i=0;i<128;i++) if(v.rgbButtons[i]&0x80) buttons[i/32]|=1u<<(i%32);
        if(LOWORD(v.rgdwPOV[0])!=0xffff && v.rgdwPOV[0]<36000) pov=int(v.rgdwPOV[0]);
    }
    std::wstring encode()const {
        std::wstring s=std::to_wstring(code);
        auto add=[&s](int64_t n){s+=L"|";s+=std::to_wstring(n);};
        add(vid);add(pid);add(mask);add(force);add(pov);
        for(auto v:buttons)add(v);
        for(auto v:axes)add(v);
        s+=L"|"; s+=name;
        return s;
    }
};
class Wheel {
    Discovery discovery;
    IDirectInput8W *di=nullptr;
    IDirectInputDevice8W *joy=nullptr;
    IDirectInputEffect *effect=nullptr;
    Device dev;
    HWND owner=nullptr;
    ULONGLONG next_scan=0;
    DWORD mask=0;
    bool requested=false,exclusive=false,capable=false,refused=false,playing=false;
    std::array<LONG,8> low{},high{};
    void stop() {
        if(effect && playing) effect->Stop();
        playing=false;
    }
    void relinquish() {
        stop();
        if(effect) {effect->Unload();effect->Release();effect=nullptr;}
        if(joy)joy->Unacquire();
        exclusive=false;
    }
    void disconnect() {
        discovery.pause();
        relinquish();
        if(joy){joy->Release();joy=nullptr;}
        owner=nullptr;
        dev={};
        mask=0;
        requested=capable=refused=false;
    }
    bool acquire_foreground(bool ff) {
        relinquish();
        requested=ff;
        refused=false;
        if(ff && capable) {
            if(SUCCEEDED(joy->SetCooperativeLevel(owner,DISCL_FOREGROUND|DISCL_EXCLUSIVE))
               && SUCCEEDED(joy->Acquire())) {
                exclusive=true;
                return true;
            }
            joy->Unacquire();
            refused=true;
        }
        if(FAILED(joy->SetCooperativeLevel(owner,DISCL_FOREGROUND|DISCL_NONEXCLUSIVE))) return false;
        return SUCCEEDED(joy->Acquire());
    }
    bool connect(HWND window,Device selected) {
        owner=window;
        dev=selected;
        if(FAILED(di->CreateDevice(dev.id,&joy,nullptr))||!joy) return false;
        if(FAILED(joy->SetDataFormat(&c_dfDIJoystick2))) return false;
        DIDEVCAPS caps{};
        caps.dwSize=sizeof(caps);
        capable=SUCCEEDED(joy->GetCapabilities(&caps))&&(caps.dwFlags&DIDC_FORCEFEEDBACK);
        const DWORD offsets[8]={DIJOFS_X,DIJOFS_Y,DIJOFS_Z,DIJOFS_RX,DIJOFS_RY,DIJOFS_RZ,DIJOFS_SLIDER(0),DIJOFS_SLIDER(1)};
        for(int i=0;i<8;i++){
            DIDEVICEOBJECTINSTANCEW object{};object.dwSize=sizeof(object);
            if(FAILED(joy->GetObjectInfo(&object,offsets[i],DIPH_BYOFFSET)))continue;
            mask|=1u<<i;
            DIPROPRANGE range{};
            range.diph.dwSize=sizeof(range);range.diph.dwHeaderSize=sizeof(range.diph);
            range.diph.dwHow=DIPH_BYOFFSET;range.diph.dwObj=offsets[i];
            low[i]=0;high[i]=65535;
            if(SUCCEEDED(joy->GetProperty(DIPROP_RANGE,&range.diph)) && range.lMax>range.lMin) {
                low[i]=range.lMin;high[i]=range.lMax;
            }
        }
        return mask!=0;
    }
    // Finite effects expire at the wheel on a stalled or terminated game.
    // No persistent driver settings or device gain are ever changed.
    void torque(LONG force) {
        if(!exclusive||refused||!force||GetForegroundWindow()!=owner){stop();return;}
        DWORD offset=DIJOFS_X;LONG direction=DI_FFNOMINALMAX;
        DICONSTANTFORCE settings{force};
        DIEFFECT e{};
        e.dwSize=sizeof(e);e.dwFlags=DIEFF_CARTESIAN|DIEFF_OBJECTOFFSETS;
        e.dwDuration=85000;e.dwGain=DI_FFNOMINALMAX;
        e.dwTriggerButton=DIEB_NOTRIGGER;e.cAxes=1;
        e.rgdwAxes=&offset;e.rglDirection=&direction;
        e.cbTypeSpecificParams=sizeof(settings);e.lpvTypeSpecificParams=&settings;
        if(!effect) {
            if(FAILED(joy->CreateEffect(GUID_ConstantForce,&e,&effect,nullptr))||!effect){
                refused=true;
                return;
            }
        }
        auto hr=effect->SetParameters(&e,DIEP_TYPESPECIFICPARAMS|DIEP_START);
        if(FAILED(hr)){stop();refused=true;}else playing=true;
    }
public:
    void close() {
        disconnect();
        if(di){di->Release();di=nullptr;}
        next_scan=0;
    }
    void shutdown(){close();discovery.shutdown();}
    Report sample(HWND window,int flags,int64_t force) {
        Report r;
        if(!(flags&1)){close();return r;}
        if(!window||!IsWindow(window)||GetForegroundWindow()!=window) {
            discovery.pause();
            if(joy){disconnect();next_scan=0;}
            r.code=2;
            return r;
        }
        if((flags&4)||(owner && owner!=window)){disconnect();next_scan=0;}
        auto now=GetTickCount64();
        bool found=false;
        if(!joy) {
            if(now<next_scan)return r;
            Device best;
            const int discovered=discovery.poll(best);
            if(discovered<0){next_scan=now+1000;r.code=-1;return r;}
            if(!discovered || !best.score)return r;
            discovery.pause();
            if(!di && FAILED(DirectInput8Create(GetModuleHandleW(nullptr),DIRECTINPUT_VERSION,IID_IDirectInput8W,reinterpret_cast<void**>(&di),nullptr))){
                next_scan=now+1400;r.code=-1;return r;
            }
            if(!connect(window,best)){disconnect();next_scan=now+1400;r.code=3;return r;}
            found=true;
        }
        r.name=dev.name;r.vid=dev.vid;r.pid=dev.pid;r.mask=mask;
        bool enable=bool(flags&2);
        if((found||requested!=enable) && !acquire_foreground(enable)){
            disconnect();r.code=3;next_scan=now+620;return r;
        }
        DIJOYSTATE2 state{};
        auto read=[&](){
            joy->Poll();return joy->GetDeviceState(sizeof(state),&state);
        };
        auto hr=read();
        if(hr==DIERR_INPUTLOST||hr==DIERR_NOTACQUIRED){
            stop();
            if(SUCCEEDED(joy->Acquire())) hr=read();
        }
        if(FAILED(hr)){
            disconnect();next_scan=now+530;
            r.code=hr==DIERR_OTHERAPPHASPRIO?3:0;return r;
        }
        r.code=1;
        r.read(state,low,high);
        // Never apply last frame's force to a just-attached device.
        torque((found||!enable)?0:bound_force(force));
        r.force=refused?3:(!capable?0:(exclusive?2:1));
        return r;
    }
};
} // namespace rk
