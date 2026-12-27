// ELF NT_ANDROID_TYPE_IDENT. This build uses no NDK toolchain.
#define STR1(x) #x
#define STR(x) STR1(x)
__asm__(".pushsection .note.android.ident,\"a\",%note\n"
        ".balign 4\n.long 8, 4, 1\n.asciz \"Android\"\n"
        ".long " STR(BIONIC_API) "\n.popsection\n");
