# computer use 能力：Windows-MCP 安装与接口

## 定义

| 项 | 值 |
|---|---|
| 能力 | 读取 Windows 界面 + 模拟鼠标键盘 |
| 项目 | `github.com/CursorTouch/Windows-MCP`（MIT），Win 10/11 |
| 形态 | **MCP 服务**，不是 skill；工具名前缀 `mcp__windows-mcp__*` |
| 机制 | Windows UI Automation 文字树 + 输入模拟；无需视觉模型、无需 API key |
| 排除项 | SkillHub `Computer Use`（Xvfb/XFCE，仅 Linux）、`Computer Use Macos/Linux`；这些在 Windows 不可用 |

## 安装

```bash
python -m pip install uv          # 得到 uv.exe / uvx.exe
uvx windows-mcp --help            # 自动解析兼容版本并装依赖
uvx windows-mcp serve --help      # 确认 serve 可用
```

版本规则：`windows-mcp` 0.8.8 要求 Python >= 3.14。无 3.14 时 `uvx` 自动回退到 0.8.5，`serve` 与工具集完整可用；要上最新版先 `uv python install 3.14`。服务由 MCP 客户端以 stdio 拉起，无需手工常驻。

## 配置

写 `~/.workbuddy/mcp.json`（**不带点前缀**）。文件已存在时只合并 `windows-mcp`，不得覆盖其他条目。

```json
{
  "mcpServers": {
    "windows-mcp": {
      "command": "C:\\Users\\<USER>\\path\\to\\uvx.exe",
      "args": ["windows-mcp", "serve"],
      "env": { "ANONYMIZED_TELEMETRY": "false", "POSTHOG_API_KEY": "" }
    }
  }
}
```

- `command` 必须是 **uvx.exe 绝对路径**：MCP 客户端不一定继承系统 PATH。
- `env` 两项用于关闭遥测：项目默认 `ANONYMIZED_TELEMETRY=true`，会向 PostHog 发送匿名用量；key 置空可跳过客户端初始化。
- 默认 transport = stdio。改用 HTTP 才需要 `--transport sse|streamable-http`、`--host`、`--port`、`--auth-key`。

## 信任启用

1. 侧边栏「专家·技能·连接器」→「连接器」页签 → 右上角「自定义连接器」。
2. 找到 `windows-mcp` → 点「信任」→ 打开启用开关。
3. 配置在客户端启动时读取；列表里看不到就彻底退出（含托盘）再重开。
4. 验证：调用只读工具 `DisplayInventory`，返回分辨率 / DPI / 缩放即握手成功。

## 工具速查

| 类别 | 工具 | 关键参数 |
|---|---|---|
| 界面 | `Snapshot` | 默认 `use_vision=false`、`use_ui_tree=true` → 文字版元素树；`use_dom=true` 读网页题干；`use_vision=true` 才返图 |
| 界面 | `Screenshot` | 跳过 UI 树的快速截图；`use_annotation=false` 拿干净图，用于看勾选状态 |
| 界面 | `DisplayInventory` | 无参数，纯读显示器元数据，适合做连通性探针 |
| 输入 | `Click` | `loc=[x,y]` 或元素 `label`/`id`；button、clicks |
| 输入 | `MultiSelect` | `locs=[[x,y],...]` + `press_ctrl=false` → **顺序连点任意坐标**，可把选项与按钮合并 |
| 输入 | `MultiEdit` / `Type` / `Scroll` / `Shortcut` / `Move` / `Clipboard` | — |
| 系统 | `App` | `mode=switch` 聚焦窗口、`mode=launch` 启动程序 |
| 系统 | `PowerShell` / `FileSystem` / `Registry` / `Process` / `Notification` | 高权限，谨慎 |
| 辅助 | `Wait` / `WaitFor` / `Scrape` | — |

## 坐标换算

截图输出含 `Screenshot Coordinate Scale`（125% 缩放屏常见 1.333333）。

```
屏幕坐标 = 图片像素坐标 × scale
例：图片 (689,521) -> 屏幕 (919,695)；图片 (1396,347) -> 屏幕 (1861,463)
```

UI 树给出的是屏幕坐标，直接使用，不要二次换算。换机器、换缩放、选项数变化都会改变坐标，每轮从 UI 树重新取。

## 性能

实际循环是「读界面 → 模型判断 → 调动作 → 读界面确认」，慢在**往返轮次与每轮推理**，不在传图识图（默认根本不传图）。单次工具执行约 0.2–0.5 s。提速手段见 `SKILL.md` §3：合并点击、只读文字、以完成率代替截图验证。

## 安全与排错

- `PowerShell` / `FileSystem` / `Registry` 权限很大，只在本人机器启用，不接来路不明的服务。
- 「信任」是刻意的安全闸门，配置写对但不点等于没配。
- 提交类操作不可逆，执行前把答案汇总给用户。
- 排错顺序：`mcp.json` 路径与 JSON 合法性 → `command` 是否绝对路径且终端能跑通 → 是否信任并彻底重启 → `DisplayInventory` 能否调通；首次启动可能因装依赖超时，重试一次。
