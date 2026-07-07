<p align="center">
  <img src="Sources/FlyByApp/Resources/Assets.xcassets/AppIcon.appiconset/flyby-app-icon-256.png" width="120" alt="FlyBy" />
</p>

<h1 align="center">FlyBy</h1>

<p align="center"><b>会飞的专注计时器</b> · A macOS focus timer that ends with a flight.</p>

<p align="center">
  时间到,或 Codex / Claude Code 跑完的那一刻,<br/>
  一架纸飞机带着你的提醒,飞过整个屏幕。
</p>

---

## 特性

- ⏱️ **专注 & 番茄钟** — 任意倒计时,或专注/休息循环。给这次专注起个名字("深度工作""读 30 分钟"),时间到,飞过来的就是这句话。
- 🛫 **让 AI 自己起飞** — 接入一次 Codex 或 Claude Code,之后每次跑完自动起飞,不用守着终端;横幅还会告诉你是哪个项目刚落地。
- 🎉 **一次真的会被看见的完成** — 纸飞机或火箭掠过你正在用的那块屏幕。悬停暂停,点一下送走,其它地方点击照常穿透。
- 🔒 **本地、私密** — 只在菜单栏,不占 Dock;无账号、无云、无追踪,全部留在你的 Mac。

## 下载

前往 **[Releases](../../releases/latest)** 下载最新版,或访问 **[bailuostudio.com/flyby](https://bailuostudio.com/flyby/)**。

需要 macOS 13 或更高版本。

## 从源码构建

需要 macOS 13+ 与 Xcode。

```bash
git clone https://github.com/baiyisn123/flyby.git
cd flyby
open FlyBy.xcodeproj        # 选择 FlyBy scheme 运行
# 或命令行构建:
xcodebuild -scheme FlyBy -configuration Release build
```

## 许可

[MIT](LICENSE) © bailuostudio
