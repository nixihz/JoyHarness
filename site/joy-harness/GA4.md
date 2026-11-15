# Joy Harness GA4

2026-11-13 已为官网 `https://joy-harness.u1.fan/` 创建独立 GA4 属性，并随网站版本 `1.0.1` 发布。

| 项 | 值 |
| --- | --- |
| Analytics 账号 | `accounts/416075996`（u1.fan 有一点范） |
| GA4 属性 | `properties/564007484`（Joy Harness｜joy-harness.u1.fan） |
| Web 数据流 | `properties/564007484/dataStreams/16329679734` |
| 测量 ID | `G-WX0FB45K4Z` |
| 数据流网址 | `https://joy-harness.u1.fan` |
| 关键事件 | `page_view`，按会话计一次 |
| 自定义维度 | `content_language`，事件级，当前页面取值 `zh` |

测量 ID 和 `content_language` 在 `dist/index.html` 的 gtag 配置中。静态站更新后执行：

```sh
app-platform package ./site/joy-harness --output ./site/outputs/joy-harness-1.0.1.zip
app-platform --server https://app.u1.fan publish ./site/joy-harness --update
```

本次发布前应使用 `app-platform run ./site/joy-harness --bind 127.0.0.1:0` 做临时预览，确认页面返回 HTTP 200 且载入 `G-WX0FB45K4Z`；发布后检查 `https://joy-harness.u1.fan/`。

增强型衡量、Google Signals 和广告个性化需要在 GA4 管理界面中配置；Admin API 不暴露这些开关。
