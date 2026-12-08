#import "NVNotice.h"
#import <dlfcn.h>
#import <mach/mach.h>
#import <mach/vm_page_size.h>
#import <string.h>

typedef void *(*NV_DomainGet)(void);
typedef void *(*NV_ThreadAttach)(void *);
typedef void *(*NV_DomainAssemblyOpen)(void *, const char *);
typedef void *(*NV_AssemblyGetImage)(void *);
typedef int (*NV_ImageGetClassCount)(void *);
typedef void *(*NV_ImageGetClass)(void *, int);
typedef const char *(*NV_ClassGetName)(void *);
typedef void *(*NV_ClassGetMethods)(void *, void **);
typedef const char *(*NV_MethodGetName)(void *);

static void *NVNoticeStub(void) { return NULL; }

static void NVAppendLog(const char *msg) {
    @autoreleasepool {
        NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/nv_notice.log"];
        NSString *line = [NSString stringWithFormat:@"%s\n", msg ? msg : ""];
        NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:path];
        if (!fh) {
            [line writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
            return;
        }
        @try {
            [fh seekToEndOfFile];
            [fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
            [fh closeFile];
        } @catch (NSException *e) {
        }
    }
}

// MethodInfo 头两个指针分别是 virtualMethodPointer / invoker_method（旧版是 methodPointer / invoker）。
// 两槽都换成空实现，并把页面临时改成可写（__DATA_CONST 需要 VM_PROT_COPY 才能脱离共享缓存）。
static BOOL NVPatchMethodPointer(void *method) {
    if (!method) return NO;
    void **slot = (void **)method;
    vm_address_t page = (vm_address_t)method & ~((vm_address_t)vm_page_size - 1);
    kern_return_t kr = vm_protect(mach_task_self(), page, (vm_size_t)vm_page_size, false,
                                  VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    if (kr != KERN_SUCCESS) {
        char buf[256];
        snprintf(buf, sizeof(buf), "vm_protect failed kr=%d method=%p", (int)kr, method);
        NVAppendLog(buf);
        return NO;
    }
    slot[0] = (void *)NVNoticeStub;
    slot[1] = (void *)NVNoticeStub;
    __sync_synchronize();
    return YES;
}

static BOOL NVNameInList(const char *name, const char *const *list) {
    if (!name) return NO;
    for (int i = 0; list[i]; i++) {
        if (strcmp(name, list[i]) == 0) return YES;
    }
    return NO;
}

static int NVProcessClass(void *cls, const char *const *methodNames, const char *logTag) {
    if (!cls) return 0;
    NV_ClassGetMethods class_get_methods = (NV_ClassGetMethods)dlsym(RTLD_DEFAULT, "il2cpp_class_get_methods");
    NV_MethodGetName method_get_name = (NV_MethodGetName)dlsym(RTLD_DEFAULT, "il2cpp_method_get_name");
    if (!class_get_methods || !method_get_name) return 0;
    int patched = 0;
    void *iter = NULL;
    while (1) {
        void *m = class_get_methods(cls, &iter);
        if (!m) break;
        const char *name = method_get_name(m);
        if (NVNameInList(name, methodNames)) {
            BOOL ok = NVPatchMethodPointer(m);
            char buf[256];
            snprintf(buf, sizeof(buf), "%s patch %s %s", logTag, name, ok ? "OK" : "FAIL");
            NVAppendLog(buf);
            NSLog(@"[NVNotice] %s", buf);
            patched += ok ? 1 : 0;
        }
    }
    return patched;
}

void NVNeuterNotice(void) {
    static const char *kClasses[] = {"UINotice", "NoticeView", "Notice", NULL};
    static const char *kMethods[] = {"UpdateNotice", "updateNotice", "ShowNotice",
                                     "Show", "Open", "SetNotice", "SetData", NULL};

    NV_DomainGet domain_get = (NV_DomainGet)dlsym(RTLD_DEFAULT, "il2cpp_domain_get");
    NV_ThreadAttach thread_attach = (NV_ThreadAttach)dlsym(RTLD_DEFAULT, "il2cpp_thread_attach");
    NV_DomainAssemblyOpen domain_assembly_open = (NV_DomainAssemblyOpen)dlsym(RTLD_DEFAULT, "il2cpp_domain_assembly_open");
    NV_AssemblyGetImage assembly_get_image = (NV_AssemblyGetImage)dlsym(RTLD_DEFAULT, "il2cpp_assembly_get_image");
    NV_ImageGetClassCount image_get_class_count = (NV_ImageGetClassCount)dlsym(RTLD_DEFAULT, "il2cpp_image_get_class_count");
    NV_ImageGetClass image_get_class = (NV_ImageGetClass)dlsym(RTLD_DEFAULT, "il2cpp_image_get_class");
    NV_ClassGetName class_get_name = (NV_ClassGetName)dlsym(RTLD_DEFAULT, "il2cpp_class_get_name");

    if (!domain_get || !thread_attach || !domain_assembly_open || !assembly_get_image ||
        !image_get_class_count || !image_get_class || !class_get_name) {
        const char *miss = "NVNeuterNotice: dlsym miss";
        NVAppendLog(miss);
        NSLog(@"[NVNotice] %s", miss);
        return;
    }

    void *domain = domain_get();
    if (!domain) {
        NVAppendLog("NVNeuterNotice: domain nil (il2cpp not initialized yet)");
        NSLog(@"[NVNotice] domain nil");
        return;
    }
    thread_attach(domain);

    void *assembly = domain_assembly_open(domain, "Assembly-CSharp");
    if (!assembly) {
        NVAppendLog("NVNeuterNotice: Assembly-CSharp not found");
        NSLog(@"[NVNotice] Assembly-CSharp not found");
        return;
    }
    void *image = assembly_get_image(assembly);
    if (!image) {
        NVAppendLog("NVNeuterNotice: image nil");
        NSLog(@"[NVNotice] image nil");
        return;
    }

    int total = 0;
    int count = image_get_class_count(image);
    char hdr[128];
    snprintf(hdr, sizeof(hdr), "NVNeuterNotice: image classes=%d", count);
    NVAppendLog(hdr);
    NSLog(@"[NVNotice] %s", hdr);

    for (int i = 0; i < count; i++) {
        void *cls = image_get_class(image, i);
        const char *name = cls ? class_get_name(cls) : NULL;
        if (!name) continue;
        for (int k = 0; kClasses[k]; k++) {
            if (strcmp(name, kClasses[k]) == 0) {
                total += NVProcessClass(cls, kMethods, name);
                break;
            }
        }
    }
    snprintf(hdr, sizeof(hdr), "NVNeuterNotice: patched=%d", total);
    NVAppendLog(hdr);
    NSLog(@"[NVNotice] %s", hdr);
}
