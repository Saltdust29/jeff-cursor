# JeffCursor · 陆行鲨杰夫 macOS 桌面光标

<p align="center">
  <img src="assets/preview.png" alt="JeffCursor 换装与动作预览" width="780" />
</p>

一只纯原生 **Swift + AppKit + CoreGraphics** 打造的《漫威争锋》风 Q 版陆行鲨杰夫（Jeff the Land Shark）桌面光标小伙伴。纯本地离线运行、零第三方依赖、不占 Dock、全空间与多显示器支持，使用 **静止全屏透明容器 + GPU `CALayer` + `CADisplayLink` 锁帧（支持 120Hz ProMotion）**，实测 CPU 仅约 0.5%。

## 互动玩法

- **小跑跟随**：帧率无关弹簧物理平滑追随鼠标，宽眼距呆萌大眼实时看向光标，跑动时会吐着粉舌头摇摆小肥爪、甩尾巴、晃动金铭牌。
- **潜行冲刺（Hide & Seek）**：快速大幅移动鼠标时，杰夫会一头扎进水花里，只露背鳍破浪冲刺，追上后跃出水面。
- **左键咬一口**：开心跳起露上下排鲨鱼牙咬咬，弹出爱心与星光。
- **右键吐泡泡**：向前吐出标志性的治愈水泡泡。
- **滚轮打滚**：滚动页面时顺着方向翻跟头。
- **拖动拽着走**：按住鼠标拖动时身体前倾用力拽。
- **猛晃鼠标眩晕**：左右快速晃动鼠标会让杰夫转起双蚊香眼、歪嘴吐舌、头顶冒星星。
- **闲置趴趴睡**：鼠标静止约 10 秒后大肥肚趴地打盹、吹睡泡泡、飘 `z Z`；再次移动鼠标会被吓一跳醒来。

## 内置 3 套皮肤

1. **经典大肥鲨 (Marvel Rivals)**（灰蓝胖身、标志性红项圈 + 晃动金铭牌、呆萌双眼大舌头）
2. **墨镜观光鲨**（酷炫墨镜 + 夏威夷彩色花环）
3. **咩咩睡衣鲨**（毛绒羊羊睡衣 + 星空睡帽 + 小金铃 + 炭黑小肥爪）

## 快速编译与运行

系统要求：**macOS 13+**（macOS 14+ 自动启用原生 `CADisplayLink` 高刷锁帧），已安装 Xcode 或 Command Line Tools。

```bash
git clone https://github.com/Saltdust29/jeff-cursor.git
cd jeff-cursor
chmod +x build-app.sh
./build-app.sh
open dist/JeffCursor.app
```

运行后在 macOS 顶部菜单栏找到 **鲨鱼鳍图标** 即可随时换装、调整大小、切换跟随手感、逗逗杰夫或隐藏/退出。

如需开机自启，可将 `dist/JeffCursor.app` 拖入「应用程序（`/Applications`）」，并在「系统设置 → 通用 → 登录项」中添加。

## 许可证

[MIT License](LICENSE)
