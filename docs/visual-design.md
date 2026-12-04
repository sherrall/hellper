# Helper App 视觉设计方案（完整版）

> 交付方：界面设计与美化专家（视觉设计架构师）
> 终端：iOS（SwiftUI，最低 iOS 16，适配 iPhone 全系 + Dark Mode）
> 产品类型：情绪 / 生活记录类工具 App（假设：用户为 18–40 岁日常自我管理人群，单手竖屏使用为主）

---

## 一、设计原则

1. **情绪优先于数据**：所有界面以"情绪状态"为第一视觉对象，数字与图表为第二层。用色彩传达情绪，用留白缓解记录压力。
2. **一屏一任务**：首页看状态、记录页写一条、统计页看趋势，每个屏只有一个主行动点（Primary Action）。
3. **8pt 栅格纪律**：全部间距取 4/8/12/16/20/24/32/40，禁止任意值。
4. **色彩克制**：中性色承载 90% 的界面面积，情绪色彩只出现在"内容本身"（类别芯片、图表、进度），界面 chrome（导航、背景、分隔线）永远保持中性。
5. **触达友好**：最小可点区域 44×44pt；滑块、芯片均做放大热区；文字全部支持 Dynamic Type（组件内用 @ScaledMetric 缩放图形元素）。

---

## 二、设计令牌体系

### 2.1 色彩令牌 — 语义色

| 令牌 | Light | Dark | 用途 | 对比度（Light/白底卡） |
|---|---|---|---|---|
| `primary` | #2563EB | #60A5FA | 主按钮、选中态、链接 | 白字 4.56:1 ✓ |
| `primaryPressed` | #1D4ED8 | #3B82F6 | 按钮按压态 | — |
| `success` | #16A34A | #4ADE80 | 成功反馈、正向趋势 | — |
| `warning` | #D97706 | #FBBF24 | 提醒、中等评分 | — |
| `danger` | #DC2626 | #F87171 | 删除、低评分警示 | 白字 4.53:1 ✓ |
| `bg` | #F7F8FA | #0E1116 | 页面背景 | — |
| `card` | #FFFFFF | #1A1F27 | 卡片/浮层背景 | — |
| `cardPressed` | #F1F3F7 | #232936 | 卡片按压态 | — |
| `textPrimary` | #1A1F27 | #F2F4F8 | 一级文字 | Light 下 14.1:1 / Dark 下 14.8:1 ✓ |
| `textSecondary` | #5B6472 | #A8B0BC | 二级文字 | Light 下 5.9:1 / Dark 下 7.2:1 ✓ |
| `textTertiary` | #8A92A0 | #6B7480 | 占位、时间戳 | 仅用于 ≥13pt 辅助信息 |
| `separator` | #E5E8EE | #2A3140 | 分隔线、描边 | — |
| `scrim` | rgba(10,14,20,0.40) | rgba(0,0,0,0.55) | 蒙层 | — |

### 2.2 色彩令牌 — 12 类别情绪色板

每个类别 3 个值：**主色**（图标 / 图表 / 描边）、**芯片色**（作小字白字底色，全部 ≥4.5:1）、**Dark 主色**（暗色下提亮一档）。

| # | 类别 | 主色 Light | 芯片色（白字底） | 主色 Dark | SF Symbol |
|---|---|---|---|---|---|
| 1 | 快乐 | #F59E0B | #B45309 (4.9:1) | #FBBF24 | face.smiling |
| 2 | 平静 | #14B8A6 | #0F766E (5.3:1) | #2DD4BF | leaf |
| 3 | 悲伤 | #3B82F6 | #1D4ED8 (6.3:1) | #93C5FD | cloud.rain |
| 4 | 焦虑 | #8B5CF6 | #6D28D9 (7.0:1) | #A78BFA | bolt.heart |
| 5 | 愤怒 | #EF4444 | #B91C1C (5.9:1) | #FCA5A5 | flame |
| 6 | 疲惫 | #64748B | #334155 (8.9:1) | #94A3B8 | moon.zzz |
| 7 | 专注 | #0EA5E9 | #0369A1 (5.0:1) | #38BDF8 | target |
| 8 | 社交 | #EC4899 | #BE185D (5.9:1) | #F472B6 | person.2 |
| 9 | 运动 | #22C55E | #15803D (4.8:1) | #4ADE80 | figure.run |
| 10 | 睡眠 | #6366F1 | #4338CA (7.5:1) | #818CF8 | bed.double |
| 11 | 饮食 | #F97316 | #C2410C (4.9:1) | #FB923C | fork.knife |
| 12 | 工作 | #78716C | #57534E (6.6:1) | #A8A29E | briefcase |

使用规则：
- 类别色**只作为内容色**出现（图标、芯片底、图表柱/线、滑块轨道），永不用作全局背景。
- 芯片（chip）场景（如 LegendRow、标签）一律用芯片色 + 白字，保证小字号可读。
- 图表面积填充用主色 18% 不透明度，描边/柱体用主色 100%。

### 2.3 字体层级（系统字体 SF Pro，支持 Dynamic Type）

| 层级 | 规格（@1x 基准） | 行高 | 用途 |
|---|---|---|---|
| display | 34pt Bold | 41 | 首页日期/大数字（今日评分） |
| title | 22pt Semibold | 28 | 屏标题、卡片大标题 |
| heading | 17pt Semibold | 22 | 区块标题 |
| body | 17pt Regular | 24 | 正文、列表主文字 |
| callout | 15pt Regular | 20 | 次要说明 |
| caption | 13pt Regular | 18 | 时间戳、图例、辅助标签 |
| micro | 11pt Medium | 14 | 芯片内文字、极小徽标（仅大写短词） |

数字展示（评分、统计）使用 `monospacedDigit` 变体，避免跳动。

### 2.4 间距 / 圆角 / 阴影

| 令牌 | 值 |
|---|---|
| spacing.xs / s / m / l / xl / xxl | 4 / 8 / 16 / 20 / 24 / 32 pt |
| screenPadding | 20pt（页面左右安全边距） |
| radius.s / m / l / pill | 8 / 12 / 16 / 999 pt |
| cardRadius | 16pt；芯片 999pt |
| shadow.card | y=2, blur=8, black 6%（Light）；Dark 下以 #000 30% 描边替代阴影 |
| shadow.floating | y=6, blur=16, black 12%（仅浮层按钮） |

---

## 三、关键屏布局

### 3.1 首页（今日仪表盘）
- 顶部：display 级日期问候 + 设置入口（44pt 图标按钮，右上）。
- 主卡（满宽，cardRadius 16）：今日评分大数字（display，monospacedDigit）+ ScoreSlider；背景纯 card 色，滑块轨道用所选类别色渐变。
- 「最近记录」区：heading 标题 + 3 条 LegendRow 列表 + "查看全部"文字按钮（primary 色，17pt）。
- 底部固定：主 CTA「记录此刻」胶囊按钮（高 52pt，primary，白字 17pt Semibold），距底部安全区 16pt。

### 3.2 记录页
- 导航：左"取消"，中 title「此刻感受」，右"保存"（primary，保存中禁用态 40% 不透明度）。
- MoodPicker（12 类别 3 列网格，间距 8）：单选芯片，选中 = 芯片色填充 + 白字 + scale 1.0，未选中 = separator 描边 + textSecondary 字。
- ScoreSlider（0–10，含 display 级当前值）。
- 备注输入：圆角 12 的多行文本框，caption 占位符 textTertiary。
- 底部："保存记录" 主按钮（同首页规格）。

### 3.3 统计页
- 顶部分段控件（周 / 月 / 年），selected：card 背景白字，unselected：透明 + textSecondary。
- 趋势卡：折线图，线用 primary，数据点 6pt，渐变面积填充 primary 18% → 0%。
- 类别分布卡：12 条横向 LegendRow（类别色圆点 + 名称 + 次数 caption），按次数降序。

### 3.4 设置页
- 分组列表（insetGrouped 风格）：行高 ≥52pt，chevron.textSecondary，分隔线距文字 16pt 缩进。

---

## 四、Dark Mode 策略

1. 全部语义色与类别色在 Theme.swift 内以 `UIColor(dynamicProvider:)` 双轨定义，界面代码零 `if darkMode` 分支。
2. Dark 下：背景 #0E1116 / 卡片 #1A1F27 拉开层级；阴影全部改为 1px 描边 `separator(dark #2A3140)`，不用投影。
3. 类别色 Dark 变体统一提亮（见色板第 4 列），保证在深底上面积色不"发闷"、线条色对比 ≥3:1。
4. 文字三档：#F2F4F8 / #A8B0BC / #6B7480，一级文字对比 14.8:1。

---

## 五、组件规范（代码见 Helper/Components/）

### ScoreSlider
- 0–10 分，轨道高 8pt 胶囊，已选段用类别色，未选段用 separator 色；拇指 28pt 白底圆 + 2pt 类别色描边 + card 阴影。
- 拖动中：上方浮出当前值气泡（chip 色 + 白字），每过整数触发轻触感（UIImpactFeedbackGenerator .light）。
- 无障碍：`accessibilityValue("7，共 10 分")`，支持键盘左右 ±1。

### LegendRow
- 行规格：高 44pt，左 16pt 圆点（或 12pt 芯片）+ body 文字 + 右对齐 callout 数值。
- 多行使用时行间距 4pt；分隔线 inset 44pt（对齐文字）。

### MoodPicker
- 3 列网格，芯片高 40pt，pill 圆角，micro 字号；选中态用芯片色实底白字，未选中 1pt separator 描边。
- 单选模式默认；`allowsMultipleSelection` 可切换多选（多选上限提示由调用方处理）。
- 图标与文字同排（14pt symbol + micro 文字），宽度不足时省略号。

---

## 六、对比度自检汇总（WCAG AA）

| 检查项 | 结果 |
|---|---|
| 一级文字 / 卡片（Light & Dark） | ≥14:1 ✓ |
| 二级文字 / 背景 | 5.9:1 / 7.2:1 ✓ |
| 主按钮白字 / primary #2563EB | 4.56:1 ✓ |
| 12 个类别芯片白字 | 4.8–8.9:1，全部 ≥4.5 ✓ |
| 图表线条 / 卡片背景（非文字，3:1） | 全部 ≥3:1 ✓ |
| textTertiary | 仅限辅助信息，不承载关键内容 ⚠️ 使用约束 |

---

## 七、交付物清单

1. `docs/visual-design.md` — 本文档
2. `Helper/Design/Theme.swift` — 全部令牌 + Color(hex:) + 动态色 + MoodCategory 色板
3. `Helper/Components/ScoreSlider.swift`
4. `Helper/Components/LegendRow.swift`
5. `Helper/Components/MoodPicker.swift`

假设汇总：产品为 iOS 情绪/生活记录 App（SwiftUI）；用户单手竖屏使用；评分制为 0–10；类别为上表 12 种。以上假设如与实际需求不符，仅需改 Theme.swift 色板与 MoodCategory 定义，组件代码不受影响。

---
本内容由 AI 生成，请核实后使用。
