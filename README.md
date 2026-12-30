# rime-fuma-hint

一个轻量、通用的 **Rime 辅码 / 拆字提示 Lua 滤镜**。

平时默认关闭、零性能开销、不打扰正常打字；需要查某个字的辅码时，按一下快捷键（默认 `Ctrl + /`），候选字旁立刻显示对应的辅码，查完再按一下即可关闭。

> 图文与视频讲解：[给 Rime 做了一个按需开关的辅码提示滤镜 — y4code.xin](https://y4code.xin/notes/rime-fuma-hint/)

![rime-fuma-hint 演示效果](assets/demo.gif)

```text
关闭时： 1.无  2.五  3.物  4.误  5.勿
开启后： 1.无 hg·yz/hg·hg·pp·gz  2.五 hg·uu·ve·hg  3.物 nq·wu  4.误 yj·wu  5.勿 bc·pp·pp
```

## 特性

- **按需开关，平时零打扰**：内置方案开关（`reset: 0`），支持快捷键随时切换（默认 `Ctrl + /`），也可在 `F4` / `` Ctrl + ` `` 方案选单中切换。
- **全面兼容各种辅码方案**：
  - **雾凇拼音部件拆字（`radical_pinyin`）**：自动读取你本地 `radical_pinyin.schema.yaml` 的 `speller/algebra` 拼写运算规则，开箱自动适配**全拼、小鹤、自然码、微软、搜狗、智能 ABC、紫光、拼音加加**乃至**自定义魔改双拼**；也内置了上述 8 种预设供显式指定。
  - **任意形码 / 音形辅码词库（`.reverse.bin`）**：兼容小鹤形码、自然码辅码、墨奇、虎码、五笔、郑码、仓颉、笔画等任意 Rime 反查词典，支持同时挂载多个词典。
  - **纯文本辅码表（`.txt` / `.dict.yaml`）**：即使你的辅码方案没有编译 `.reverse.bin`（如 `aux_code.txt`、OpenCC 码表），也能直接加载，自动识别 `字=码`、`字<Tab>码`、`字 码1,码2` 等常见格式。
  - **自定义清洗规则（`code_format`）**：支持标准 Rime `xform` / `xlit` / `erase` 正则，轻松从音形混合编码（如 `wu;bc`）中提取辅码或替换符号。
- **灵活的显示控制**：支持仅单字 / 词组首字 / 全字显示、拆法按长度排序、限制最大显示条数、自定义分隔符与前后缀，兼顾横向与竖排候选框。
- **跨平台 & 广泛版本兼容**：兼容鼠须管（Squirrel）、小狼毫（Weasel）、fcitx5-rime、ibus-rime、仓输入法（Hamster）、同文（Trime），同时兼容新旧版 `librime-lua`（Lua 5.1 / LuaJIT / 5.3 / 5.4）。

---

## 快速安装

### 1. 复制 Lua 脚本

将本仓库的 [`lua/fuma_hint.lua`](lua/fuma_hint.lua) 复制到你的 Rime 用户目录的 `lua/` 文件夹下：

| 平台 / 前端 | 默认 Rime 用户目录 |
| :--- | :--- |
| macOS（鼠须管 Squirrel） | `~/Library/Rime/lua/` |
| Windows（小狼毫 Weasel） | `%APPDATA%\Rime\lua\` |
| Linux（fcitx5-rime） | `~/.local/share/fcitx5/rime/lua/` |
| Linux（ibus-rime） | `~/.config/ibus/rime/lua/` |

### 2. 在方案补丁中挂载滤镜与开关

在你的输入方案对应的 `*.custom.yaml`（以雾凇拼音小鹤双拼 `double_pinyin_flypy.custom.yaml` 为例）中加入以下补丁：

```yaml
patch:
  # 1. 添加开关（默认关闭）
  switches/+:
    - name: fuma_hint
      states: [ 辅码关, 辅码开 ]
      abbrev: [ 关, 辅 ]
      reset: 0

  # 2. 在滤镜末尾挂载（必须在 corrector、traditionalize、uniquifier 之后）
  engine/filters/+:
    - lua_filter@*fuma_hint

  # 3. 绑定切换快捷键（可按习惯修改）
  key_binder/bindings/+:
    - { when: always, accept: Control+slash, toggle: fuma_hint }

  # 4. 滤镜参数
  fuma_hint:
    dictionary: radical_pinyin
    speller_mode: auto
    max_codes: 2
    part_separator: "·"
```

> **老版 `librime-lua` 说明**：如果你的前端不支持 `lua_filter@*模块名` 语法，可在 `rime.lua` 中添加 `fuma_hint = require("fuma_hint")`，并将上面第 2 步改为 `- lua_filter@fuma_hint`。

### 3. 重新部署

在输入法菜单点击「重新部署」（macOS 鼠须管也可在终端运行 `"/Library/Input Methods/Squirrel.app/Contents/MacOS/Squirrel" --reload`），然后按 **`Ctrl + /`** 即可开启/关闭辅码提示。

---

## 不同辅码方案的配置示例

完整即插即用补丁均在 [`examples/`](examples/) 目录下：

| 你的方案 | 推荐配置 | 示例文件 |
| :--- | :--- | :--- |
| **雾凇拼音 + 小鹤双拼** | `dictionary: radical_pinyin` + `speller_mode: auto` | [`examples/double_pinyin_flypy.custom.yaml`](examples/double_pinyin_flypy.custom.yaml) |
| **雾凇拼音全拼** | `dictionary: radical_pinyin` + `speller_mode: auto` + `max_codes: 1` | [`examples/rime_ice.custom.yaml`](examples/rime_ice.custom.yaml) |
| **其他双拼 + 部件拆字**<br>（自然码 / 微软 / 搜狗 / 智能 ABC / 紫光 / 加加） | `dictionary: radical_pinyin` + `speller_mode: auto`（或显式填对应预设名） | [`examples/double_pinyin_generic.custom.yaml`](examples/double_pinyin_generic.custom.yaml) |
| **小鹤形码 / 自然码辅码 / 墨奇 / 虎码 / 五笔 / 郑码 / 笔画**<br>（已编译 `.reverse.bin`） | `dictionary: <词典名>` + `speller_mode: raw`（可选 `code_format` 提取辅码） | [`examples/reverse_dict_fuma.custom.yaml`](examples/reverse_dict_fuma.custom.yaml) |
| **纯文本辅码表**<br>（`aux_code.txt` / OpenCC 码表 / `.dict.yaml`） | `dict_file: <相对或绝对路径>` + `speller_mode: raw` | [`examples/txt_aux_fuma.custom.yaml`](examples/txt_aux_fuma.custom.yaml) |

---

## 完整配置项说明

所有配置项均写在方案的 `fuma_hint:` 节点下（均有合理默认值，按需覆写即可）：

| 参数 | 类型 | 默认值 | 说明 |
| :--- | :--- | :--- | :--- |
| `option_name` | string | `fuma_hint` | 绑定的 `switches` 开关名。设为 `always` 或 `""` 可常驻开启 |
| `dictionary` | string | `radical_pinyin` | 单个 Rime 反查词典名（对应 `build/<名>.reverse.bin`） |
| `dictionaries` | list | — | 多个 Rime 反查词典名列表（优先级高于 `dictionary`） |
| `dict_file` | string | — | 单个纯文本辅码文件路径（相对路径基于 Rime 用户目录） |
| `dict_files` | list | — | 多个纯文本辅码文件路径列表（可与 `dictionary` 同时使用） |
| `speller_mode` | string | `auto` | 编码转换模式：<br>• `auto`：自动读取对应方案的 `speller/algebra`，无则原样展示<br>• `raw`：强制原样展示（推荐纯形码、TXT 码表使用）<br>• 内置预设：`pinyin` / `flypy` / `double_pinyin`（或 `zrm`）/ `mspy` / `sogou` / `abc` / `ziguang` / `jiajia` |
| `algebra_schema` | string | 同首词典名 | 显式指定从哪个 schema 读取 `speller/algebra`（如词典名与方案名不同时） |
| `code_format` | list | — | 标准 Rime `Projection` 正则规则（`xform` / `xlit` / `erase`），在拆分前对原始编码做清洗 |
| `scope` | string | `single` | 显示范围：`single`（仅单字）/ `first`（单字及词组首字）/ `all`（词组每个字） |
| `max_codes` | int | `2` | 每个字最多显示几条辅码（设为 `0` 表示不限制） |
| `sort_by_length` | bool | `true` | 是否按长度由短到长排序（部件拆字建议 `true`，形码词典若需保持原序可设 `false`） |
| `split_delimiter` | string | `'` | 原始编码中的部件分隔符（如 `bao'pie'pie` 中的 `'`） |
| `part_separator` | string | `·` | 部件拆字显示时的分隔符（设为 `""` 则紧凑拼接为 `bcpppp`） |
| `code_separator` | string | `/` | 同一字有多条辅码时的分隔符（如 `ww·yu/kz·yu`） |
| `word_separator` | string | `" "` | `scope: all` 时词组中各字辅码之间的分隔符 |
| `prefix` / `suffix` | string | `""` | 辅码整体前后缀（例如设为 `[` 和 `]` 显示为 `[bc·pp·pp]`） |
| `tags` | list | `[abc]` | 仅在指定 segment tag 生效，避免干扰反查、计算器、日期等功能 |

---

## 常见问题

**1. 为什么在词典里查不到辅码？**
- 若使用 `dictionary`，请确认该词典在你的方案 `schema/dependencies` 中已声明，且重新部署后 `build/` 目录下已生成 `<词典名>.reverse.bin`。
- 若使用 `dict_file`，请确认路径是相对于 Rime 用户目录的路径（或绝对路径）。

**2. 快捷键 `Ctrl + /` 与其他软件冲突怎么办？**
在 `*.custom.yaml` 里把 `Control+slash` 改成你顺手的组合即可，例如：
- `Control+Shift+5`（同时可加一条 `Control+Shift+percent` 兼容小狼毫）
- `Control+Shift+H`
- 或干脆不绑快捷键，需要时按 `F4` / `` Ctrl + ` `` 在方案选单中切换。

**3. 会不会影响错音提示（`corrector`）或用户词库调频？**
不会。将 `lua_filter@*fuma_hint` 放在 `engine/filters` 末尾，它会在保留已有 `comment` 的前提下追加辅码，并通过 `to_shadow_candidate` 包装展示，不影响原有选词记忆与词频。

---

## 相关链接

- 图文教程与设计说明：[给 Rime 做了一个按需开关的辅码提示滤镜](https://y4code.xin/notes/rime-fuma-hint/)
- 作者主页：[MrYu4 · y4code.xin](https://y4code.xin/)

## License

[MIT](LICENSE)
