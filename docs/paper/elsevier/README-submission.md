# 投稿清单（AEU / Integration / Microelectronics Journal）

## 文件

| 文件 | 用途 |
|---|---|
| `main.tex` | Elsevier `elsarticle` 模板，Overleaf 直接编译 |
| `submission.docx` | Word 版（无 LaTeX 时使用） |
| `../../results/fig_ber.png` | 图 1（300 dpi 级别，1600×1000）|
| `../../results/fig_mode.png` | 图 2（1400×900）|

## 编译（LaTeX）

```
# Overleaf: 新建项目 → 上传 main.tex + fig_ber.png + fig_mode.png → 编译
# 本地: pdflatex main.tex（两次，生成参考文献）
```

`main.tex` 中图片路径为 `../../results/`，上传时把两张 png 放到同级 `figures/` 并改路径即可。

## 投稿前检查

- [ ] 标题 / 摘要（约 200 词）/ 关键词（5 个）
- [ ] 作者：Qiaomu Li，单作者
- [ ] 图 1、图 2 分辨率 ≥ 300 dpi
- [ ] 表格 4 张（策略、功能、误码率、模式分布、综合 —— 共 5 张）
- [ ] 参考文献 5 条
- [x] Cover letter（cover-letter.txt）
- [x] Highlights（highlights.txt，每条 ≤ 85 字符）
- [ ] 声明：无利益冲突；AI 辅助声明

## 目标刊

1. AEU – International Journal of Electronics and Communications（Elsevier，Q3）
2. Integration, the VLSI Journal（Elsevier，Q3）
3. Microelectronics Journal（Elsevier，Q3）
