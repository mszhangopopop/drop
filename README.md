# iosdumpDrop

灵动岛液态水滴通知动画，设置实时生效无需注销。

最低 iOS 15.0，arm64 / arm64e。

## 编译

需要 Theos

    make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless

roothide 需要 roothide 版 Theos：

    make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=roothide
