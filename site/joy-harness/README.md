# Joy Harness 介绍页

静态单页，发布为应用平台的 `joy-harness` 应用。

- 线上地址：<https://joy-harness.u1.fan/>（`/x/joy-harness/` 会跳转到这里）
- 清单：`apps.yaml`，静态入口 `dist/`
- 页面只使用相对路径，因此同时适配子域根路径和 `/x/joy-harness/` 挂载前缀

## 本地预览

```bash
python3 -m http.server 4173 --directory site/joy-harness/dist
```

或用平台 CLI 校验并预览：

```bash
app-platform run site/joy-harness --bind 127.0.0.1:4173
```

命令会输出带 `/x/joy-harness/` 前缀的 `previewUrl`，直接访问该地址。

## 发布

```bash
app-platform --server https://app.u1.fan publish site/joy-harness --update
```

首次发布去掉 `--update`。发布后检查：

```bash
curl -sS -o /dev/null -w '%{http_code}\n' https://joy-harness.u1.fan/
curl -sS -o /dev/null -w '%{http_code}\n' https://app.u1.fan/api/health
```

## 更新内容

- 正文与文案：`dist/index.html`
- 样式：`dist/styles.css`
- 交互（导航、截图切换、入场）：`dist/app.js`
- 图片：`dist/assets/`，截图由 `docs/images/` 的 PNG 转成 WebP，品牌图取自 `assets/brand/`

改完文案或样式后重新发布；若这次改动需要新的版本号，同时更新 `apps.yaml` 的 `version`。

仓库的 `.gitignore` 忽略了 `dist/`，提交页面文件时需要用 `git add -f site/joy-harness/dist`。

## 服务器侧

子域由 nginx 反代到平台进程，配置在服务器
`/etc/nginx/conf.d/joy-harness.u1.fan.conf`，复用 `wildcard.u1.fan` 证书。平台侧按 Host
返回对应应用，无需为页面单独部署静态目录。
