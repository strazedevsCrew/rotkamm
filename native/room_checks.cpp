#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include "room.hpp"
#include <cassert>
#include <cstdio>
int main(){
    rk::RoomLink link;
    assert(link.status(2,0)==L"OFF");
    for(int port:{-10,0,2,65536})assert(link.status(1,port)==L"PORT");
    std::string s="Visit https://test-game-fixture-room.trycloudflare.com |";
    for(auto c:s)link.parse(&c,1);
    assert(link.address()==L"WAIT");
    s=" INF Registered tunnel connection xyz";
    link.parse(s.data(),s.size());
    assert(link.address()==L"test-game-fixture-room");
    link.close();
    s="https://invalid.domain.trycloudflare.com Registered tunnel connection";
    link.parse(s.data(),s.size());
    assert(link.address()==L"WAIT");
    link.close();
    std::puts("PASS room lifecycle, restricted host and split pipe records");
}
