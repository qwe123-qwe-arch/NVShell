import io

p = 'NVShell/NVMaxWorld.swift'
s = io.open(p, encoding='utf-8').read()

if 'showQuality' in s:
    print('already patched')
else:
    s = s.replace(
        '@State private var showAboutUs = false',
        '@State private var showAboutUs = false\n@State private var showQuality = false', 1)
    s = s.replace(
        'NVMaxRow(icon: "rectangle", title: "\u72b6\u6001\u680f\u6a21\u5f0f"',
        'NVMaxRow(icon: "wand.and.stars", title: "\u5bfc\u51fa\u753b\u8d28", subtitle: "2K/4K/8K \u00b7 90-240fps", value: nil) { showQuality = true }\nNVMaxHairline()\nNVMaxRow(icon: "rectangle", title: "\u72b6\u6001\u680f\u6a21\u5f0f"', 1)
    s = s.replace(
        '.fullScreenCover(isPresented: $showAboutUs) {',
        '.fullScreenCover(isPresented: $showQuality) { NVMaxQuality(shown: $showQuality) }\n.fullScreenCover(isPresented: $showAboutUs) {', 1)
    io.open(p, 'w', encoding='utf-8').write(s)
    print('patched ok')
