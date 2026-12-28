// Link probe only. A real application must create a current GL context.
#include <EGL/egl.h>
#include <GLES2/gl2.h>
#include <SLES/OpenSLES.h>

SLInterfaceID engine_id(void) {
    return SL_IID_ENGINE;
}

SLresult probe_media(SLuint32 *count) {
    if (eglGetCurrentContext() != EGL_NO_CONTEXT)
        glClear(GL_COLOR_BUFFER_BIT);
    return slQueryNumSupportedEngineInterfaces(count);
}
