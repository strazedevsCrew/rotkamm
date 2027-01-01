// Minimal Godot 4.5 GDExtension binding. DLL and EXE are both x86-64.
#include "wheel.hpp"
#include "room.hpp"
#include "gdextension_interface.h"
namespace {
using I=int64_t;
GDExtensionInterfaceGetProcAddress api=nullptr;
GDExtensionClassLibraryPtr lib=nullptr;
GDExtensionInterfaceStringNameNewWithLatin1Chars make_name=nullptr;
GDExtensionInterfaceStringNewWithWideChars make_string=nullptr;
GDExtensionPtrDestructor drop_name=nullptr,drop_string=nullptr;
GDExtensionTypeFromVariantConstructorFunc read_int=nullptr;
GDExtensionVariantFromTypeConstructorFunc wrap_string=nullptr;
GDExtensionInterfaceVariantGetType variant_type=nullptr;
rk::Wheel wheel;
rk::RoomLink room;
template<class T> T get(const char *s){return reinterpret_cast<T>(api(s));}
struct Name{
    alignas(8) unsigned char storage[8]{};
    explicit Name(const char *s){make_name(storage,s,false);}
    ~Name(){drop_name(storage);}
    operator void*(){return storage;}
};
std::wstring request(void *context,I hwnd,I flags,I force) {
    if(context==&room)return room.status(hwnd,flags);
    return wheel.sample(reinterpret_cast<HWND>(hwnd),static_cast<int>(flags),force).encode();
}
void call(void *context,GDExtensionClassInstancePtr,const GDExtensionConstVariantPtr *args,GDExtensionInt n,GDExtensionVariantPtr ret,GDExtensionCallError *error) {
    error->error=GDEXTENSION_CALL_OK;
    if(n!=3) {
        error->error=n>3?GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS:GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS;
        error->expected=3;return;
    }
    I a[3]{};
    for(int k=0;k<3;k++){
        if(variant_type(args[k])!=GDEXTENSION_VARIANT_TYPE_INT){
            error->error=GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
            error->argument=k;error->expected=GDEXTENSION_VARIANT_TYPE_INT;return;
        }
        read_int(&a[k],const_cast<void*>(args[k]));
    }
    alignas(8) unsigned char value[8]{};
    make_string(value,request(context,a[0],a[1],a[2]).c_str());
    wrap_string(ret,value);
    drop_string(value);
}
void ptrcall(void *context,GDExtensionClassInstancePtr,const GDExtensionConstTypePtr *args,GDExtensionTypePtr ret) {
    const auto s=request(context,*static_cast<const I*>(args[0]),*static_cast<const I*>(args[1]),*static_cast<const I*>(args[2]));
    drop_string(ret);
    make_string(ret,s.c_str());
}
void init(void*,GDExtensionInitializationLevel level){
    if(level!=GDEXTENSION_INITIALIZATION_SCENE)return;
    make_name=get<GDExtensionInterfaceStringNameNewWithLatin1Chars>("string_name_new_with_latin1_chars");
    make_string=get<GDExtensionInterfaceStringNewWithWideChars>("string_new_with_wide_chars");
    auto destroy=get<GDExtensionInterfaceVariantGetPtrDestructor>("variant_get_ptr_destructor");
    drop_name=destroy(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
    drop_string=destroy(GDEXTENSION_VARIANT_TYPE_STRING);
    read_int=get<GDExtensionInterfaceGetVariantToTypeConstructor>("get_variant_to_type_constructor")(GDEXTENSION_VARIANT_TYPE_INT);
    wrap_string=get<GDExtensionInterfaceGetVariantFromTypeConstructor>("get_variant_from_type_constructor")(GDEXTENSION_VARIANT_TYPE_STRING);
    variant_type=get<GDExtensionInterfaceVariantGetType>("variant_get_type");
    Name key("RotkammWheel"),parent("RefCounted"),method("sample"),empty(""),hwnd("hwnd"),flags("mode"),force("effort");
    GDExtensionClassCreationInfo5 desc{};
    desc.is_abstract=true;desc.is_exposed=true;
    desc.free_instance_func=[](void*,GDExtensionClassInstancePtr){};
    get<GDExtensionInterfaceClassdbRegisterExtensionClass5>("classdb_register_extension_class5")(lib,key,parent,&desc);
    const auto integer=GDEXTENSION_VARIANT_TYPE_INT;
    const auto i64=GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64;
    alignas(8) unsigned char hint[8]{};
    make_string(hint,L"");
    GDExtensionPropertyInfo params[3]={{integer,hwnd,empty,0,hint,6},{integer,flags,empty,0,hint,6},{integer,force,empty,0,hint,6}};
    GDExtensionClassMethodArgumentMetadata meta[3]={i64,i64,i64};
    GDExtensionPropertyInfo result{GDEXTENSION_VARIANT_TYPE_STRING,empty,empty,0,hint,6};
    GDExtensionClassMethodInfo info{};
    info.name=method;
    info.call_func=call;
    info.ptrcall_func=ptrcall;
    info.method_flags=GDEXTENSION_METHOD_FLAG_NORMAL|GDEXTENSION_METHOD_FLAG_STATIC;
    info.has_return_value=true;
    info.return_value_info=&result;
    info.argument_count=3;
    info.arguments_info=params;
    info.arguments_metadata=meta;
    get<GDExtensionInterfaceClassdbRegisterExtensionClassMethod>("classdb_register_extension_class_method")(lib,key,&info);
    Name session("RotkammTunnel"),status("status"),op("operation"),port("port"),spare("reserved");
    get<GDExtensionInterfaceClassdbRegisterExtensionClass5>("classdb_register_extension_class5")(lib,session,parent,&desc);
    params[0].name=op;params[1].name=port;params[2].name=spare;
    info.name=status;
    info.method_userdata=&room;
    get<GDExtensionInterfaceClassdbRegisterExtensionClassMethod>("classdb_register_extension_class_method")(lib,session,&info);
    drop_string(hint);
}
void deinit(void*,GDExtensionInitializationLevel level){
    if(level!=GDEXTENSION_INITIALIZATION_SCENE)return;
    room.close();
    Name session("RotkammTunnel");
    get<GDExtensionInterfaceClassdbUnregisterExtensionClass>("classdb_unregister_extension_class")(lib,session);
    wheel.shutdown();
    Name key("RotkammWheel");
    get<GDExtensionInterfaceClassdbUnregisterExtensionClass>("classdb_unregister_extension_class")(lib,key);
}
}
extern "C" __declspec(dllexport) GDExtensionBool rotkamm_wheel_init(GDExtensionInterfaceGetProcAddress lookup,GDExtensionClassLibraryPtr library,GDExtensionInitialization *s) {
    api=lookup;lib=library;
    s->minimum_initialization_level=GDEXTENSION_INITIALIZATION_SCENE;
    s->initialize=init;s->deinitialize=deinit;s->userdata=nullptr;
    return true;
}
