# agy-statusline

为 **Google Antigravity CLI（`agy`）** 加一个仿 Claude Code 风格的底部状态栏：模型、思考强度、上下文进度条与剩余 token、token 速度、5 小时/每周额度，以及按情况推荐的快捷键。

[English](#english)

```
auto · Gemini 4 Neon · xhigh                                      ← agy 自带的默认状态栏（保留）
Gemini 4 Neon │ ◆ 思考 xhigh │ ██░░░░░░░░  18% 189k/1.0M 剩 859k │ ⚡  80 tok/s │ ● 工作中
Gemini额度 5小时  14% 已用 · 剩  86% ↻ 1h34m │ 每周  22% 已用 · 剩  78% ↻ 3d18h
⌨  Esc 取消当前操作 · Ctrl+O 展开工具输出
```

## 功能

| 行 | 内容 |
|---|---|
| 第 1 行 | 模型名 · 思考强度（low / medium / high / xhigh / max）· 10 格上下文进度条 + 已用/总量/剩余 token · token 速度 · 工作状态 |
| 第 2 行 | 5 小时与每周额度：已用 %、剩余 %、重置倒计时。Gemini 模型显示 Gemini 额度，Claude 等第三方模型自动切换到第三方额度 |
| 第 3 行 | 智能提示：上下文过半提示 `/compact`、额度紧张提示 `/model`、工作中提示 `Esc`；其余时间每 15 秒轮换常用快捷键 |

- 颜色与 Claude Code 一致：低于 50% 绿色，50% 起黄色，80% 起红色。
- 终端宽度不足 96 列时自动省略状态段，避免第一行被截断。
- 叠加在 agy 默认状态栏下方（`stack_with_default: true`），执行模式等原生信息不丢失。
- 纯本地运行，只依赖 `bash`、`jq`、`perl`，不联网、不读取任何凭据。

## 安装

前提：已安装 `agy`（测试版本 1.5.20），以及 `jq`（macOS：`brew install jq`；Debian/Ubuntu：`sudo apt install jq`）。

```bash
git clone https://github.com/jiasongji/agy-statusline.git
cd agy-statusline && ./install.sh
```

或一行安装：

```bash
curl -fsSL https://raw.githubusercontent.com/jiasongji/agy-statusline/main/install.sh | bash
```

安装脚本会：

1. 把 `statusline.sh` 复制到 `~/.gemini/antigravity-cli/statusline/`；
2. 备份 `~/.gemini/antigravity-cli/settings.json`（`settings.json.bak-时间戳`）；
3. 在其中写入：

```json
"statusLine": {
  "type": "command",
  "command": "/home/you/.gemini/antigravity-cli/statusline/statusline.sh",
  "stack_with_default": true
}
```

重新打开 `agy` 即可。配置目录不在默认位置时，用 `AGY_CONFIG_DIR=/path ./install.sh` 指定。

不想改配置文件，也可以只对单次会话试用：

```bash
agy --settings '{"statusLine":{"type":"command","command":"/path/to/statusline.sh","stack_with_default":true}}'
```

## 关闭与卸载

- 临时关闭：在 agy 里输入 `/statusline off`（`/statusline on` 重新打开）
- 恢复默认：`/statusline delete`，或运行 `./uninstall.sh`（同时删除脚本与缓存）

## token 速度是怎么算的

agy 的状态栏 JSON **只在每次模型调用结束后**更新 token 计数，并且不提供 API 耗时（没有 Claude Code 的 `total_api_duration_ms`），所以速度由脚本自己计时：

> 速度 = 本次新增输出 token ÷（从 `agent_state` 变为 `working`，或上一次计数更新，到这次计数更新的用时）

这个用时包含思考和工具调用时间，数值会偏保守；生成过程中显示上一次的值，刚启动时显示 `-`。计时状态存在 `$TMPDIR/agy-statusline/<conversation_id>`。

## 自定义

agy 会把一段 JSON 通过 stdin 传给状态栏命令，完整示例见 [`examples/sample-input.json`](examples/sample-input.json)。常用字段：

| 字段 | 含义 |
|---|---|
| `model.display_name` / `model.effort` | 模型名（带强度后缀，如 `(Low)`）/ 思考强度 |
| `context_window.used_percentage` / `context_window_size` | 上下文占用 % / 窗口大小 |
| `context_window.total_input_tokens` / `total_output_tokens` | 累计输入 / 输出 token（每次模型调用后更新） |
| `quota.<gemini\|3p>-<5h\|weekly>.remaining_fraction` / `reset_in_seconds` | 额度剩余比例 / 重置倒计时 |
| `agent_state` | `authenticating` / `initializing` / `idle` / `working` |
| `cycle_mode` | 执行模式（`auto` 等） |
| `terminal_width` | 终端列数 |
| `conversation_id`、`cwd`、`workspace`、`sandbox`、`plan_tier`、`version` | 其他信息 |

本地预览效果：

```bash
./statusline.sh < examples/sample-input.json; echo
```

想只显示自定义状态栏、不叠加默认行，把 `stack_with_default` 改为 `false`。

## 兼容性

- 在 macOS + agy 1.5.20 上实测；Linux 理论可用（只用到 POSIX 工具与 perl）。
- Windows 原生终端不支持（需要 bash），可在 WSL 中使用。
- 字段来自 agy 实际传入的 JSON，新版本如有变更欢迎提 Issue / PR。

## 许可

MIT

---

## English

A Claude Code–style status line for **Google Antigravity CLI (`agy`)**: model, reasoning effort, a context-usage bar with remaining tokens, token speed, 5-hour / weekly quota with reset countdowns, and context-aware shortcut tips. The UI text is in Simplified Chinese; edit `statusline.sh` to translate the labels.

**Install** (requires `jq` and `perl`):

```bash
git clone https://github.com/jiasongji/agy-statusline.git && cd agy-statusline && ./install.sh
```

The installer copies the script to `~/.gemini/antigravity-cli/statusline/`, backs up `settings.json`, and adds a `statusLine` entry with `stack_with_default: true` (keeps agy's built-in line above it). Restart `agy`. Use `/statusline off` to hide it, `./uninstall.sh` or `/statusline delete` to revert.

**Token speed:** agy updates token counts only after each model call and exposes no API duration, so the script times it itself: new output tokens ÷ time since the agent started working (or since the previous update). It includes thinking and tool time, so it reads slightly low.

See [`examples/sample-input.json`](examples/sample-input.json) for the JSON agy pipes to the command.
