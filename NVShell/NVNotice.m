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

// Unity 2018.3 的 il2cpp MethodInfo 头字段不是“方法指针在前”：老布局 offset0 很可能是 name，
// 直接改槽 0/1 会把 name/klass 写坏，运行时一访问就 SIGSEGV（139）。
// 这里先用 dladdr 判定哪些槽真的指向可执行镜像，再只改这些代码指针槽。
static int NVPatchMethodInfo(void *method, const char *methodName, const char *namePtr) {
    if (!method) return 0;
    void **slot = (void **)method;
    // 先确认 name 指针确实落在结构体前 6 个槽之一，否则说明布局判断不可靠，直接放弃写入。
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
    snprintf(buf, sizeof(buf), "patched %s slots=%d,%d", methodName ? methodName : "?",
             codeSlots[0], nCode > 1 ? codeSlots[1] : -1);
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

static int NVProcessClass(void *cls, const char *const *methodNames,
                          NV_ClassGetMethods class_get_methods, NV_MethodGetName method_get_name) {
    if (!cls) return 0;
    int patched = 0;
    void *iter = NULL;
    while (1) {
        void *m = class_get_methods(cls, &iter);
        if (!m) break;
        const char *name = method_get_name(m);
        if (NVNameInList(name, methodNames)) {
            patched += NVPatchMethodInfo(m, name, name);
        }
    }
    return patched;
}

// 必须在主线程、Unity 已跑起来后调用；用 il2cpp 导出 API 找到公告类并只替换代码指针槽。
void NVNeuterNotice(void) {
    static const char *kClasses[] = {"UINotice", "NoticeView", "Notice", NULL};
    static const char *kMethods[] = {"UpdateNotice", "updateNotice", "ShowNotice",
                                     "SetNotice", "Show", "Open", NULL};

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

    void *assembly = domain_assembly_open(domain, "Assembly-CSharp");
    if (!assembly) {
        NVAppendLog("NVNeuterNotice: Assembly-CSharp not found");
        return;
    }
    void *image = assembly_get_image(assembly);
    if (!image) {
        NVAppendLog("NVNeuterNotice: image nil");
        return;
    }

    int count = image_get_class_count(image);
    int total = 0;
    char hdr[128];
    snprintf(hdr, sizeof(hdr), "classes=%d", count);
    NVAppendLog(hdr);

    for (int i = 0; i < count; i++) {
        void *cls = image_get_class(image, i);
        const char *name = cls ? class_get_name(cls) : NULL;
        if (!name) continue;
        for (int k = 0; kClasses[k]; k++) {
            if (strcmp(name, kClasses[k]) == 0) {
                total += NVProcessClass(cls, kMethods, class_get_methods, method_get_name);
                break;
            }
        }
    }
    snprintf(hdr, sizeof(hdr), "done patched=%d", total);
    NVAppendLog(hdr);
}
