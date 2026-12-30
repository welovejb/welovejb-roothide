//
//  ptrauth_sign_constant_compat.h
//  Build compatibility shim.
//
//  Newer Xcode toolchains reject ptrauth_sign_constant when the pointer
//  argument is an integer constant, because compile-time signing requires a
//  global variable or function address. badRecovery passes a constant value
//  to keep a fake return address; signing it at runtime with the same key and
//  discriminator produces the same pointer value.
//
//  This header is force-included only for the badRecovery target via
//  OTHER_CFLAGS in project.pbxproj. It does not change any source file.
//  OTHER_CFLAGS also applies to the target's assembly file (badRecovery.s),
//  so skip the contents for assembler input.
//

#ifndef __ASSEMBLER__
#include <ptrauth.h>

#undef ptrauth_sign_constant
#define ptrauth_sign_constant(value, key, discriminator) \
    ptrauth_sign_unauthenticated((value), (key), (discriminator))
#endif
