# 废弃教堂怪物少女系列 · 视觉设定与 AI 绘图提示词手册

本手册汇总了四位角色（薇尔莉特、赛琳娜、玛格丽特、奥萝拉）的完整视觉设定、统一构图与光影规范、正向/反向绘图提示词（Prompt），以及适用于 ComfyUI 的套图生图工作流参数建议。

---

## 一、 系列统一视觉与构图规范

为确保四张立绘在视觉上形成高度统一的美术套图（Series Portraits），所有角色提示词均严格锁定以下共通参数：

* **艺术风格**：布面古典彩色油画（`traditional oil painting on canvas`），带有厚涂肌理与可见笔触（`thick visible impasto brushstrokes, aged varnish texture`）。
* **镜头构图**：居中对称半身平视立绘（`symmetrical centered upper body portrait, medium close-up, eye-level angle, waist-up framing`），保持一致的头肩比例。
* **光影与色调比例**：
  * **70% 幽冷环境暗调**：石板蓝与炭灰阴影（`muted slate-blue and charcoal-grey ambient shadows`）。
  * **30% 暖色焦点主光**：暖琥珀金轮廓光与胸前信物光源（`warm amber-gold focal glow`），配合从左上方破碎彩窗斜射入的体积月光（`volumetric pale moonlight beams`）。
* **共同背景**：同一座破败废弃的哥特式教堂内部（`inside a vast abandoned gothic church ruin`），包含风化石拱、残破石柱、破碎彩绘花窗与漂浮尘埃微粒。
* **怪物眼部共性**：全员均为**纯黑眼白（`black sclera`）**搭配各具特质的**异色非人瞳孔**。
* **手部防崩坏设计**：全员均采用**宽大衣袖、盐纱或垂坠织物完全包裹并遮掩双手**，避免 AI 生成多余或畸形手指，同时增强宗教与奇幻氛围。

---

## 二、 角色专属正面提示词（Positive Prompts）

### 1. 薇尔莉特（Violet · 盐纱圣女）
* **角色设定**：三百年前被献上祭坛的圣女，背负“自愿殉礼”虚假传说与盐寒。
* **眼部特征**：黑眼白 + 苍白荧光冰蓝瞳孔（`pale glowing ice-blue pupils`）。
* **手部遮掩与独有信物**：长白袖与半透明结晶盐纱完全包裹双手，在胸前捧着点燃的**【橙色蜡烛】**，心口有一道发光的玫瑰状裂痕。

```text
traditional oil painting on canvas, thick visible impasto brushstrokes, aged varnish texture, museum fine art portrait, symmetrical centered upper body portrait, medium close-up, eye-level angle, waist-up framing, upright posture, front-facing slight 3/4 turn, 1girl, Violet, solo,

melancholic expression, sorrowful gaze, pale saintly woman, monstrous saint, non-human eyes, (black sclera: 1.4), (pale glowing ice-blue pupils: 1.3), long flowing silver hair blowing gently, translucent veil made of crystallized salt draped over head and shoulders, pale ivory ceremonial gown, tattered white fabric, long draping sleeves completely covering and hiding hands, hands entirely concealed inside white sleeves and salt veil cloth, no bare hands or fingers visible, rose-shaped glowing crack at the center of the chest,

(holding a lit orange wax candle with cloth-wrapped concealed hands at chest level: 1.4), hands completely hidden inside draped fabric cradling a glowing orange wax candle, flickering orange flame, melting orange wax,

inside a vast abandoned gothic church ruin, weathered stone gothic arches, crumbling stone pillars, shattered stained glass window in upper left background, volumetric pale moonlight beams piercing through dust, floating dust motes, muted slate-blue and charcoal-grey ambient shadows, warm amber-gold focal glow from the candle illuminating face and chest, high-contrast chiaroscuro, dynamic wind lines, wind movement, masterpiece
```

---

### 2. 赛琳娜（Selena · 菌冠新娘）
* **角色设定**：在腐殖深渊与菌丝共生三百年的新娘，害怕花谢、凋零与抛弃。
* **眼部特征**：黑眼白 + 幽微荧光毒蕈黄绿瞳孔（`glowing toxic golden-green pupils`）。
* **手部遮掩与独有信物**：攀附苔藓与蕾丝的宽大破旧婚纱长袖完全遮住双手，在胸前珍重捧着散发荧光孢子的**【发光菌盖】**，头戴菌菇与藤蔓花冠。

```text
traditional oil painting on canvas, thick visible impasto brushstrokes, aged varnish texture, museum fine art portrait, symmetrical centered upper body portrait, medium close-up, eye-level angle, waist-up framing, upright posture, front-facing slight 3/4 turn, 1girl, Selena, solo,

deeply affectionate gaze, gentle longing, melancholic yet devoted expression, monstrous bride, non-human eyes, (black sclera: 1.4), (glowing toxic golden-green pupils: 1.3), mushroom crown on head, fungi and twisting vine wreath, tattered pale rustic bridal gown entangled with moss and mycelium, oversized trailing bridal sleeves with ragged lace completely covering and hiding hands, hands entirely concealed inside fabric sleeves, no bare hands or fingers visible,

(holding a large glowing bioluminescent mushroom cap with cloth-wrapped concealed hands at chest level: 1.4), hands completely hidden inside draped sleeves cradling the luminous fungal cap, glowing fungal gills, warm golden-amber and soft cyan bioluminescence, drifting glowing spores,

inside a vast abandoned gothic church ruin, weathered stone gothic arches, crumbling stone pillars overgrown with damp moss, shattered stained glass window in upper left background, volumetric pale moonlight beams piercing through dust, floating dust motes, muted slate-blue and charcoal-grey ambient shadows, warm amber-gold focal glow illuminating face and chest, high-contrast chiaroscuro, dynamic wind lines, wind movement, masterpiece
```

---

### 3. 玛格丽特（Margaret · 弦骨歌姬）
* **角色设定**：舞台戛然而止的三百年歌姬，执着于是否有人听懂最后一句挽歌。
* **眼部特征**：黑眼白 + 猩红带金斑瞳孔（`glowing crimson and gold-speckled pupils`），眼角带暗红泪妆。
* **手部遮掩与独有信物**：暗金巴洛克宽大钟形长袖完全掩盖双手，怀抱**【断弦木琴】**，袖口丝带垂挂镌刻纹理的**【安魂银铃】**，胸前绷着如弦乐般的金色细弦。

```text
traditional oil painting on canvas, thick visible impasto brushstrokes, aged varnish texture, museum fine art portrait, symmetrical centered upper body portrait, medium close-up, eye-level angle, waist-up framing, upright posture, front-facing slight 3/4 turn, 1girl, Margaret, solo,

proud yet lonely expression, melancholic dignity, sorrowful gaze, monstrous opera diva, non-human eyes, (black sclera: 1.4), (glowing crimson and gold-speckled pupils: 1.3), dark red tear makeup at corners of eyes, long dark wavy hair with antique hair ornaments, dark charcoal and warm gold layered theatrical gown, baroque gold embroidery, voluminous bell sleeves completely covering and hiding hands, hands entirely concealed inside dark embroidered sleeves, no bare hands or fingers visible, taut golden strings stretched across chest like a ribcage harp,

(cradling a weathered broken-string wooden zither in sleeve-covered hidden arms at chest level: 1.4), snapped strings curling off the antique wood, (an antique engraved silver bell hanging from a sleeve ribbon beside the zither: 1.3),

inside a vast abandoned gothic church ruin, weathered stone gothic arches, crumbling stone pillars, shattered stained glass window in upper left background, volumetric pale moonlight beams piercing through dust, floating dust motes, muted slate-blue and charcoal-grey ambient shadows, warm amber-gold focal glow illuminating face and chest, high-contrast chiaroscuro, dynamic wind lines, wind movement, masterpiece
```

---

### 4. 奥萝拉（Aurora · 钟芯人偶）
* **角色设定**：恪守三百年门禁与守望指令的发条机械人偶。
* **眼部特征**：黑眼白 + 无机质琥珀金黄铜机械瞳孔（`glowing amber-gold clockwork pupils`）。
* **手部遮掩与独有信物**：带超大荷叶边的维多利亚深色重袖完全隐藏双手，在胸前平托古朴的**【青铜齿轮】**，面部带细微瓷裂纹，胸口黄铜窗内可见精密齿轮与摆动的微型钟摆。

```text
traditional oil painting on canvas, thick visible impasto brushstrokes, aged varnish texture, museum fine art portrait, symmetrical centered upper body portrait, medium close-up, eye-level angle, waist-up framing, upright posture, front-facing slight 3/4 turn, 1girl, Aurora, solo,

calm placid gaze, quiet watchfulness, motionless expression, monstrous clockwork doll, ball-jointed doll features, non-human eyes, (black sclera: 1.4), (glowing amber-gold clockwork pupils: 1.3), faint porcelain cracks on pale skin, dark braided hair with antique ribbon, Victorian deep navy and bronze guardian dress, very long bell sleeves with oversized ruffles completely covering and hiding hands, hands entirely concealed inside heavy dark sleeves, no bare hands or fingers visible, open brass clockwork window at center of chest showing intricate gears and swinging miniature pendulum,

(holding an intricate antique bronze gear with cloth-wrapped concealed hands at chest level: 1.4), hands completely hidden inside heavy ruffled sleeves supporting the weathered bronze gear, detailed gear teeth catching warm light,

inside a vast abandoned gothic church ruin, weathered stone gothic arches, crumbling stone pillars, shattered stained glass window in upper left background, volumetric pale moonlight beams piercing through dust, floating dust motes, muted slate-blue and charcoal-grey ambient shadows, warm amber-gold focal glow illuminating face and chest, high-contrast chiaroscuro, dynamic wind lines, wind movement, masterpiece
```

---

## 三、 通用反向提示词（Negative Prompt）

适用于 SDXL / Illustrious / Pony 等架构底模，重点抑制手部裸露崩坏、现代元素以及数码平涂画风漂移：

```text
bare hands, visible fingers, extra fingers, mutated hands, malformed hands, outstretched arms, reaching hands, claw hands, 3d render, cgi, anime cel shading, flat color, digital airbrush, smooth plastic skin, photorealistic, modern photography, electric lights, candles on pews, modern furniture, bright daylight, oversaturated, watermark, signature, frame, border, split screen, text, blurry face, deformed pupils, human white sclera
```

---

## 四、 ComfyUI 批量套图生图参数建议

### 1. 基础采样器（KSampler）
* **分辨率**：`832 × 1216`（2:3）或 `896 × 1152`（3:4）
* **采样器 / 调度器**：
  * SDXL 系：`dpmpp_2m_sde` + `karras`，步数 `28 - 35`，CFG `5.5 - 7.0`
  * FLUX.1 系：`euler` + `simple`，步数 `25 - 30`，CFG `1.0`（`FluxGuidance` 设为 `3.0 - 3.5`）

### 2. 构图与风格锁定节点（推荐先抽出一张满意的“母版图”作为参考）
1. **ControlNet - OpenPose（锁定头肩比例）**：
   * 预处理器：`DWPreprocessor`（开启身体与面部检测，**务必关闭 `detect_hand`** 以防止强行生成手指骨架）。
   * 权重：`0.75 - 0.85`，结束时机：`0.75`。
2. **ControlNet - Depth（锁定教堂空间纵深）**：
   * 预处理器：`DepthAnythingV2`。
   * 权重：`0.45 - 0.55`，结束时机：`0.50`。
3. **IP-Adapter（锁定油画厚涂肌理与 70/30 冷暖色调）**：
   * 模型：`ip-adapter-plus_sdxl_vit-h`（或 `FLUX.1-Redux`）。
   * 权重类型：`style transfer`（仅迁移画风与色温，不复制角色外貌）。
   * 权重：`0.50 - 0.65`，结束时机：`0.80`。