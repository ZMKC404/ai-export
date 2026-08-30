# ai-export

**九个网页版 AI 的全部对话，一条命令，变成你的 Markdown。**

<br>

Kimi、DeepSeek、ChatGPT、Claude、Gemini、Grok、千问、豆包、元宝。
每一家都不给你导出按钮。
你的 1124 次提问，躺在别人的浏览器里。

现在，一条命令，全部带走。

<br>

```bash
curl -fsSL https://raw.githubusercontent.com/ZMKC404/ai-export/main/install.sh | bash
```

<br>

跑起来是一个终端小菜单：自动检测/安装环境 → 选 AI → 选模式：

| 模式 | 说明 |
|---|---|
| ① 纯文本导出 | 只要对话文字（含思考过程），快 |
| ② 文字 + 附件 | 再把你上传的文件、生成的图片一起打包，**重复内容只保留一份** |

<br>

## 它凭什么全

| 常见做法 | 结果 |
|---|---|
| 复制网页文字 / 读页面 DOM | 长会话被折叠，实测 21 条只读出 4 条 |
| **Kimi：抓 `ChatService/ListMessages` 接口** | **服务端存多少，导多少，一条不漏** |

- 断点续跑：中断了重跑一遍自动继续
- 去重默认开启：附件按内容指纹判断，重复只存一份
- Agent 可执行：`ai-export.sh --ai kimi --mode full --yes` 无人值守

## 支持列表

| AI | 状态 |
|---|---|
| Kimi / DeepSeek | ✅ 已验证全量 |
| ChatGPT / Claude / Gemini / Grok / 千问 / 豆包 / 元宝 | 🧪 通用模式（实验性，网页结构差异可能要调） |

## 前置要求（一次性，约 3 分钟）

Mac + Chrome，登录要导的 AI 网页版。首次运行会自动装缺的依赖（Homebrew / Node / jq / opencli），
其中 opencli 需按提示在 Chrome 装桥接插件（`opencli doctor` 会指引）。

## 导出结果长什么样

```
~/Downloads/对话导出/<AI名>/01-会话备份/
├── 2025-10/
│   ├── 2025-10-09-标题-199c8c89.md       ← 一个会话一个文件
│   └── 2025-10-09-标题-附件/             ← 它的附件就在旁边（已去重）
└── 2025-11/
```

<br>

**你的对话，应该属于你。**
