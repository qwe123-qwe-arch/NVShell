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
typedef void *(*NV_ClassFromName)(void *, const char *, const char *);
typedef void *(*NV_MethodFromName)(void *, const char *, int);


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
static int NVPatchMethodInfo(void *method, const char *methodName, const char *namePtr, const char *clsName) {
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

// 必须在主线程、Unity 已跑起来后调用；用 il2cpp 导出 API 找到公告类并只替换代码指针槽。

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


// 浮笙公告在 Unity 侧是按 PlayerPrefs 里的 lastNoticeVer/last_asked_version 判断“是否已看过”的，
// 只要把版本写到极大，判断就永远成立，公告不会再触发。Unity iOS 的 PlayerPrefs 落在 NSUserDefaults，
// 键名带 "unity." 前缀；这里同时写带前缀与不带前缀两套，兼容不同取值方式。
void NVPoisonNoticePrefs(void) {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    NSString *keys[] = { @"lastNoticeVer", @"last_asked_version" };
    for (int k = 0; k < 2; k++) {
        NSString *key = keys[k];
        [d setObject:@(999999) forKey:[@"unity." stringByAppendingString:key]];
        [d setObject:@(999999) forKey:key];
    }
    NSString *strKeys[] = { @"lastNoticeCN", @"lastNoticeEN", @"notice_ver" };
    for (int k = 0; k < 3; k++) {
        NSString *key = strKeys[k];
        [d setObject:@"999999" forKey:[@"unity." stringByAppendingString:key]];
        [d setObject:@"999999" forKey:key];
    }
    // Unity 侧主题：app_settings.ColorTheme 走 PlayerPrefs，2 = ThemeLight（浅色主题）
    [d setObject:@(2) forKey:@"ColorTheme"];
    [d setObject:@(2) forKey:@"unity.ColorTheme"];
    [d synchronize];
    NVAppendLog("poison notice prefs done");
}


// 用 dump.cs 得到的精确类名/方法名打补丁：NoticeView.Open(string) 与 Open(title,content)
// 之前的 kGlobal/kLocal 名字猜测没能覆盖 NoticeView，所以公告一直弹。
static int NVExactPatch(void *image, NV_ClassFromName class_from_name,
                        NV_MethodFromName method_from_name, NV_MethodGetName method_get_name) {
    if (!image || !class_from_name || !method_from_name || !method_get_name) return 0;
    int n = 0;
    struct { const char *ns; const char *cls; const char *meth; int arity; } jobs[] = {
        {"NodeVideo.UI2", "NoticeView", "Open", 1},
        {"NodeVideo.UI2", "NoticeView", "Open", 2},
        {"NodeVideo", "UINotice", "Activate", 1},
    };
    for (size_t i = 0; i < sizeof(jobs) / sizeof(jobs[0]); i++) {
        void *cls = class_from_name(image, jobs[i].ns, jobs[i].cls);
        if (!cls) { NVAppendLog("exact: class miss"); continue; }
        void *m = method_from_name(cls, jobs[i].meth, jobs[i].arity);
        if (!m) {
            char buf[160];
            snprintf(buf, sizeof(buf), "exact: method miss %s.Open/%d", jobs[i].cls, jobs[i].arity);
            NVAppendLog(buf);
            continue;
        }
        const char *mn = method_get_name(m);
        n += NVPatchMethodInfo(m, mn, mn, jobs[i].cls);
    }
    char buf[160];
    snprintf(buf, sizeof(buf), "exact patched=%d", n);
    NVAppendLog(buf);
    return n;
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
    NV_ClassFromName class_from_name = (NV_ClassFromName)dlsym(RTLD_DEFAULT, "il2cpp_class_from_name");
    NV_MethodFromName method_from_name = (NV_MethodFromName)dlsym(RTLD_DEFAULT, "il2cpp_class_get_method_from_name");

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
            total += NVExactPatch(image, class_from_name, method_from_name, method_get_name);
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
            int hit = NVExactPatch(image, class_from_name, method_from_name, method_get_name);
            hit += NVScanImage(image, count, image_get_class, class_get_name, class_get_methods, method_get_name);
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
