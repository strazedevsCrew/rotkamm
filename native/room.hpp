// Optional transport for a player-hosted ROTKAMM room, Windows x64.
// The only target is the game's ephemeral loopback WebSocket listener.
// No shell, service, persistent credentials, firewall rules or log files.
#pragma once
#include <windows.h>
#include <string>
#include <vector>
#include <cwchar>
#include <array>
#include <algorithm>
#include <cstdint>

namespace rk {
class RoomLink {
    HANDLE child=nullptr, job=nullptr, output=nullptr;
    std::string recent,host;
    bool registered=false;
    static std::wstring directory() {
        HMODULE module=nullptr;
        static int marker;
        if(!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS|GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                reinterpret_cast<LPCWSTR>(&marker),&module))return {};
        std::wstring file(32768,0);
        const auto n=GetModuleFileNameW(module,file.data(),static_cast<DWORD>(file.size()));
        if(!n || n>=file.size())return {};
        file.resize(n);
        return file.substr(0,file.find_last_of(L"\\/")+1)+L"Online\\";
    }
    static void release(HANDLE &h) {
        if(h && h!=INVALID_HANDLE_VALUE)CloseHandle(h);
        h=nullptr;
    }
    static std::vector<wchar_t> environment() {
        // Keep OS networking and proxy settings but never inherit a named
        // tunnel, an account token, a custom origin or a logging destination.
        std::vector<wchar_t> block;
        auto raw=GetEnvironmentStringsW();
        if(!raw)return block;
        for(auto p=raw;*p;){
            auto next=p+std::wcslen(p)+1;
            if(_wcsnicmp(p,L"TUNNEL_",7)!=0 && _wcsnicmp(p,L"CLOUDFLARED_",12)!=0
                    && _wcsnicmp(p,L"CF_",3)!=0 && _wcsnicmp(p,L"CLOUDFLARE_",11)!=0)
                block.insert(block.end(),p,next);
            p=next;
        }
        FreeEnvironmentStringsW(raw);
        if(!block.empty())block.push_back(0);
        return block;
    }
    bool open(int port) {
        auto folder=directory();
        auto env=environment();
        if(folder.empty() || env.empty())return false;
        const auto program=folder+L"cloudflared.exe";
        // An explicit local config avoids loading account settings from the user's home.
        auto cmd=L"\""+program+L"\" tunnel --config \""+folder+L"spiel.yml\" --no-autoupdate --metrics 127.0.0.1:0 --url http://127.0.0.1:"+std::to_wstring(port);
        job=CreateJobObjectW(nullptr,nullptr);
        JOBOBJECT_EXTENDED_LIMIT_INFORMATION policy{};
        policy.BasicLimitInformation.LimitFlags=JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
        if(!job || !SetInformationJobObject(job,JobObjectExtendedLimitInformation,&policy,sizeof(policy)))return false;
        SECURITY_ATTRIBUTES sa{sizeof(sa),nullptr,TRUE};
        HANDLE writer=nullptr;
        if(!CreatePipe(&output,&writer,&sa,0))return false;
        HANDLE input=CreateFileW(L"NUL",GENERIC_READ,FILE_SHARE_READ|FILE_SHARE_WRITE,&sa,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,nullptr);
        SetHandleInformation(output,HANDLE_FLAG_INHERIT,0);
        STARTUPINFOEXW si{};
        si.StartupInfo.cb=sizeof(si);
        si.StartupInfo.dwFlags=STARTF_USESTDHANDLES|STARTF_USESHOWWINDOW;
        si.StartupInfo.wShowWindow=SW_HIDE;
        si.StartupInfo.hStdOutput=writer;
        si.StartupInfo.hStdError=writer;
        si.StartupInfo.hStdInput=input;
        SIZE_T bytes=0;
        InitializeProcThreadAttributeList(nullptr,2,0,&bytes);
        auto list=static_cast<LPPROC_THREAD_ATTRIBUTE_LIST>(HeapAlloc(GetProcessHeap(),0,bytes));
        bool created=false;
        if(list && InitializeProcThreadAttributeList(list,2,0,&bytes)){
            HANDLE inherited[]={writer,input};
            si.lpAttributeList=list;
            // Bind the new process to our job at creation. Closing the game,
            // including an abnormal exit, closes this one tunnel as well.
            if(UpdateProcThreadAttribute(list,0,PROC_THREAD_ATTRIBUTE_HANDLE_LIST,inherited,sizeof(inherited),nullptr,nullptr)
                    &&UpdateProcThreadAttribute(list,0,PROC_THREAD_ATTRIBUTE_JOB_LIST,&job,sizeof(job),nullptr,nullptr)){
                PROCESS_INFORMATION pi{};
                if(CreateProcessW(program.c_str(),cmd.data(),nullptr,nullptr,TRUE,
                        CREATE_NO_WINDOW|EXTENDED_STARTUPINFO_PRESENT|CREATE_UNICODE_ENVIRONMENT,env.data(),folder.c_str(),&si.StartupInfo,&pi)){
                    CloseHandle(pi.hThread);
                    child=pi.hProcess;
                    created=true;
                }
            }
            DeleteProcThreadAttributeList(list);
        }
        if(list)HeapFree(GetProcessHeap(),0,list);
        release(writer);release(input);
        return created;
    }
public:
    void close() {
        release(job);
        release(output);
        release(child);
        recent.clear();
        host.clear();
        registered=false;
    }
    void parse(const char *p,size_t n) {
        recent.append(p,n);
        if(recent.size()>16384)recent.erase(0,recent.size()-16384);
        const auto end=recent.find(".trycloudflare.com");
        if(end!=std::string::npos && host.empty()){
            const auto prefix=recent.rfind("https://",end);
            if(prefix!=std::string::npos && end>prefix+8 && end-prefix<=71){
                auto label=recent.substr(prefix+8,end-prefix-8);
                if(label.size()>5 && label.find_first_not_of("abcdefghijklmnopqrstuvwxyz0123456789-")==std::string::npos)
                    host=label;
            }
        }
        if(recent.find("Registered tunnel connection")!=std::string::npos)registered=true;
    }
    std::wstring address()const {
        return registered && !host.empty()?std::wstring(host.begin(),host.end()):L"WAIT";
    }
    std::wstring status(int64_t action,int64_t port) {
        if(action==0){close();return L"OFF";}
        if(action==1){
            if(port<1024 || port>65535)return L"PORT";
            close();
            if(!open(static_cast<int>(port))){close();return L"START";}
        }
        if(!child)return L"OFF";
        std::array<char,4096> buf{};
        for(int i=0;i<4;i++){
            DWORD count=0,got=0;
            if(!PeekNamedPipe(output,nullptr,0,nullptr,&count,nullptr)||!count)break;
            if(!ReadFile(output,buf.data(),std::min<DWORD>(count,static_cast<DWORD>(buf.size())),&got,nullptr)||!got)break;
            parse(buf.data(),got);
        }
        if(WaitForSingleObject(child,0)!=WAIT_TIMEOUT){
            bool limited=recent.find("429")!=std::string::npos || recent.find("rate limit")!=std::string::npos;
            close();return limited?L"LIMIT":L"ENDED";
        }
        return address();
    }
};
}

