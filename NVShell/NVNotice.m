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
typedef void **(*NV_DomainGetAssemblies)(void *, size_t *);
typedef const char *(*NV_AssemblyGetName)(void *);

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

static int NVPatchMethodInfo(void *method, const char *methodName, const char *namePtr, const char *clsName) {
    if (!method) return 0;
    void **slot = (void **)method;
    BOOL nameFound = NO;
    for (int i = 0; i < 6; i++) {
        if ((const char *)slot[i] == namePtr) { nameFound = YES; break; }
    }
    if (!nameFound) {
        char buf[256];
        snprintf(buf, sizeof(buf), "layout unknown for %s", methodName ? methodName : "?");
        NVAppendLog(buf);
        return 0;
    }
    int codeSlots[4] = {-1, -1, -1, -1};
    int nCode = 0;
    for (int i = 0; i < 6 && nCode < 4; i++) {
        void *p = slot[i];
        if (!p) continue;
        Dl_info info;
        memset(&info, 0, sizeof(info));
        if (dladdr(p, &info) == 0 || !info.dli_fname) continue;
        const char *fname = info.dli_fname;
        if (!strstr(fname, "UnityFramework") && !strstr(fname, "NVShell")) continue;
        codeSlots[nCode++] = i;
    }
    if (nCode == 0) {
        char buf[256];
        snprintf(buf, sizeof(buf), "no code slot for %s", methodName ? methodName : "?");
        NVAppendLog(buf);
        return 0;
    }

    vm_address_t page = (vm_address_t)method & ~((vm_address_t)vm_page_size - 1);
    kern_return_t kr = vm_protect(mach_task_self(), page, (vm_size_t)vm_page_size, false,
                                  VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    if (kr != KERN_SUCCESS) {
        char buf[256];
        snprintf(buf, sizeof(buf), "vm_protect fail %s kr=%d", methodName ? methodName : "?", (int)kr);
        NVAppendLog(buf);
        return 0;
    }
    for (int i = 0; i < nCode; i++) {
        slot[codeSlots[i]] = (void *)NVNoticeStub;
    }
    __sync_synchronize();
    char buf[256];
    snprintf(buf, sizeof(buf), "patched %s.%s slots=%d,%d", clsName ? clsName : "?",
             methodName ? methodName : "?", codeSlots[0], nCode > 1 ? codeSlots[1] : -1);
    NVAppendLog(buf);
    return 1;
}

static BOOL NVNameInList(const char *name, const char *const *list) {
    if (!name) return NO;
    for (int i = 0; list[i]; i++) {
        if (strcmp(name, list[i]) == 0) return YES;
    }
    return NO;
}

static int NVProcessClass(void *cls, const char *clsName, const char *const *methodNames,
                          NV_ClassGetMethods class_get_methods, NV_MethodGetName method_get_name) {
    if (!cls) return 0;
    int patched = 0;
    void *iter = NULL;
    while (1) {
        void *m = class_get_methods(cls, &iter);
        if (!m) break;
        const char *name = method_get_name(m);
        if (NVNameInList(name, methodNames)) {
            patched += NVPatchMethodInfo(m, name, name, clsName);
        }
    }
    return patched;
}

static int NVScanImage(void *image, int count, NV_ImageGetClass image_get_class,
                       NV_ClassGetName class_get_name, NV_ClassGetMethods class_get_methods,
                       NV_MethodGetName method_get_name) {
    int total = 0;
    for (int i = 0; i < count; i++) {
        void *cls = image_get_class(image, i);
        const char *name = cls ? class_get_name(cls) : NULL;
        if (!name) continue;
        BOOL noticeClass = (strstr(name, "Notice") != NULL);
        static const char *kGlobal[] = {"UpdateNotice", "updateNotice", "ShowNotice", "SetNotice", NULL};
        static const char *kLocal[] = {"Awake", "OnEnable", "Start", "Activate", "Deactivate", "Show", "Open", "get_Notice", "set_Notice", NULL};
        total += NVProcessClass(cls, name, kGlobal, class_get_methods, method_get_name);
        if (noticeClass) {
            total += NVProcessClass(cls, name, kLocal, class_get_methods, method_get_name);
            if (strstr(name, "GetNoticeCN") != NULL) {
                static const char *kIter[] = {"MoveNext", NULL};
                total += NVProcessClass(cls, name, kIter, class_get_methods, method_get_name);
            }
            char list[1024];
            snprintf(list, sizeof(list), "class %s:", name);
            void *iter = NULL;
            int mc = 0;
            while (mc < 24) {
                void *m = class_get_methods(cls, &iter);
                if (!m) break;
                const char *mn = method_get_name(m);
                if (!mn) continue;
                size_t cur = strlen(list);
                if (cur + strlen(mn) + 8 >= sizeof(list)) break;
                snprintf(list + cur, sizeof(list) - cur, " %s", mn);
                mc++;
            }
            NVAppendLog(list);
        }
    }
    return total;
}

void NVNeuterNotice(void) {
    static int gDone = 0;
    if (gDone) return;

    NV_DomainGet domain_get = (NV_DomainGet)dlsym(RTLD_DEFAULT, "il2cpp_domain_get");
    NV_ThreadAttach thread_attach = (NV_ThreadAttach)dlsym(RTLD_DEFAULT, "il2cpp_thread_attach");
    NV_DomainAssemblyOpen domain_assembly_open = (NV_DomainAssemblyOpen)dlsym(RTLD_DEFAULT, "il2cpp_domain_assembly_open");
    NV_AssemblyGetImage assembly_get_image = (NV_AssemblyGetImage)dlsym(RTLD_DEFAULT, "il2cpp_assembly_get_image");
    NV_ImageGetClassCount image_get_class_count = (NV_ImageGetClassCount)dlsym(RTLD_DEFAULT, "il2cpp_image_get_class_count");
    NV_ImageGetClass image_get_class = (NV_ImageGetClass)dlsym(RTLD_DEFAULT, "il2cpp_image_get_class");
    NV_ClassGetName class_get_name = (NV_ClassGetName)dlsym(RTLD_DEFAULT, "il2cpp_class_get_name");
    NV_ClassGetMethods class_get_methods = (NV_ClassGetMethods)dlsym(RTLD_DEFAULT, "il2cpp_class_get_methods");
    NV_MethodGetName method_get_name = (NV_MethodGetName)dlsym(RTLD_DEFAULT, "il2cpp_method_get_name");

    if (!domain_get || !thread_attach || !domain_assembly_open || !assembly_get_image ||
        !image_get_class_count || !image_get_class || !class_get_name ||
        !class_get_methods || !method_get_name) {
        NVAppendLog("NVNeuterNotice: dlsym miss");
        return;
    }

    void *domain = domain_get();
    if (!domain) {
        NVAppendLog("NVNeuterNotice: domain nil");
        return;
    }
    thread_attach(domain);

    NV_DomainGetAssemblies domain_get_assemblies = (NV_DomainGetAssemblies)dlsym(RTLD_DEFAULT, "il2cpp_domain_get_assemblies");
    NV_AssemblyGetName assembly_get_name = (NV_AssemblyGetName)dlsym(RTLD_DEFAULT, "il2cpp_assembly_get_name");

    int total = 0;
    char hdr[256];

    if (!domain_get_assemblies || !assembly_get_name) {
        NVAppendLog("no assemblies api, fallback Assembly-CSharp");
        void *assembly = domain_assembly_open(domain, "Assembly-CSharp");
        void *image = assembly ? assembly_get_image(assembly) : NULL;
        if (image) {
            int count = image_get_class_count(image);
            snprintf(hdr, sizeof(hdr), "classes=%d", count);
            NVAppendLog(hdr);
            total += NVScanImage(image, count, image_get_class, class_get_name, class_get_methods, method_get_name);
        }
    } else {
        size_t n = 0;
        void **asms = domain_get_assemblies(domain, &n);
        snprintf(hdr, sizeof(hdr), "assemblies=%zu", n);
        NVAppendLog(hdr);
        for (size_t a = 0; a < n; a++) {
            const char *aname = assembly_get_name(asms[a]);
            void *image = assembly_get_image(asms[a]);
            if (!image) continue;
            int count = image_get_class_count(image);
            int hit = NVScanImage(image, count, image_get_class, class_get_name, class_get_methods, method_get_name);
            if (hit > 0) {
                snprintf(hdr, sizeof(hdr), "asm %s classes=%d patched=%d", aname ? aname : "?", count, hit);
                NVAppendLog(hdr);
            }
            total += hit;
        }
    }

    snprintf(hdr, sizeof(hdr), "done patched=%d", total);
    NVAppendLog(hdr);
    if (total >= 6) gDone = 1;
}
