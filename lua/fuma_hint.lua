-- rime-fuma-hint: 通用 Rime 辅码/拆字提示滤镜
-- GitHub: https://github.com/MrYu4/rime-fuma-hint
-- 支持按快捷键实时开关，兼容部件拆字（全拼 & 各类双拼）、任意 .reverse.bin 辅码词库与纯文本码表。
-- License: MIT

local M = {}

------------------------------------------------------------------------
-- UTF-8 工具（兼容 Lua 5.1 / LuaJIT / Lua 5.3 / Lua 5.4）
------------------------------------------------------------------------
local function utf8_chars(str)
    local chars = {}
    local i = 1
    local len = #str
    while i <= len do
        local b = str:byte(i)
        local char_len = 1
        if b >= 0xF0 then
            char_len = 4
        elseif b >= 0xE0 then
            char_len = 3
        elseif b >= 0xC0 then
            char_len = 2
        end
        chars[#chars + 1] = str:sub(i, i + char_len - 1)
        i = i + char_len
    end
    return chars
end

------------------------------------------------------------------------
-- 内置拼音/双拼预设（用于无 Schema algebra 时的兜底或显式指定 preset）
------------------------------------------------------------------------
local PRESETS = {
    -- 全拼
    pinyin = {
        convert = function(syl)
            return syl
        end,
    },
    -- 小鹤双拼
    flypy = {
        zero = {
            a = 'aa', o = 'oo', e = 'ee',
            ai = 'ai', an = 'an', ao = 'ao', ei = 'ei', en = 'en', er = 'er', ou = 'ou',
            ang = 'ah', eng = 'eg',
        },
        digraph = { zh = 'v', ch = 'i', sh = 'u' },
        final = {
            a = 'a', o = 'o', e = 'e', i = 'i', u = 'u', v = 'v',
            iu = 'q', ei = 'w', uan = 'r', ue = 't', ve = 't', un = 'y', uo = 'o',
            ie = 'p', ong = 's', iong = 's', ing = 'k', uai = 'k', ai = 'd',
            en = 'f', eng = 'g', iang = 'l', uang = 'l', ang = 'h', ian = 'm',
            an = 'j', ou = 'z', ia = 'x', ua = 'x', iao = 'n', ao = 'c',
            ui = 'v', ['in'] = 'b',
        },
    },
    -- 自然码双拼
    double_pinyin = {
        zero = {
            a = 'aa', o = 'oo', e = 'ee',
            ai = 'ai', an = 'an', ao = 'ao', ei = 'ei', en = 'en', er = 'er', ou = 'ou',
            ang = 'ah', eng = 'eg',
        },
        digraph = { zh = 'v', ch = 'i', sh = 'u' },
        final = {
            a = 'a', o = 'o', e = 'e', i = 'i', u = 'u', v = 'v',
            iu = 'q', ia = 'w', ua = 'w', uan = 'r', van = 'r', ue = 't', ve = 't',
            ing = 'y', uai = 'y', uo = 'o', un = 'p', vn = 'p', ong = 's', iong = 's',
            iang = 'd', uang = 'd', en = 'f', eng = 'g', ang = 'h', an = 'j',
            ao = 'k', ai = 'l', ei = 'z', ie = 'x', iao = 'c', ui = 'v',
            ou = 'b', ['in'] = 'n', ian = 'm',
        },
    },
    -- 微软双拼
    mspy = {
        zero = {
            a = 'oa', o = 'oo', e = 'oe',
            ai = 'ol', an = 'oj', ao = 'ok', ei = 'oz', en = 'of', er = 'or', ou = 'ob',
            ang = 'oh', eng = 'og',
        },
        digraph = { zh = 'v', ch = 'i', sh = 'u' },
        final = {
            a = 'a', o = 'o', e = 'e', i = 'i', u = 'u', v = 'y',
            iu = 'q', ia = 'w', ua = 'w', er = 'r', uan = 'r', van = 'r',
            ue = 't', ve = 't', uai = 'y', uo = 'o', un = 'p', vn = 'p',
            ong = 's', iong = 's', iang = 'd', uang = 'd', en = 'f', eng = 'g',
            ang = 'h', an = 'j', ao = 'k', ai = 'l', ing = ';',
            ei = 'z', ie = 'x', iao = 'c', ui = 'v', ou = 'b', ['in'] = 'n', ian = 'm',
        },
    },
    -- 搜狗双拼
    sogou = {
        zero = {
            a = 'oa', o = 'oo', e = 'oe',
            ai = 'ol', an = 'oj', ao = 'ok', ei = 'oz', en = 'of', er = 'or', ou = 'ob',
            ang = 'oh', eng = 'og',
        },
        digraph = { zh = 'v', ch = 'i', sh = 'u' },
        final = {
            a = 'a', o = 'o', e = 'e', i = 'i', u = 'u', v = 'y',
            iu = 'q', ia = 'w', ua = 'w', er = 'r', uan = 'r', van = 'r',
            ue = 't', ve = 't', uai = 'y', uo = 'o', un = 'p', vn = 'p',
            ong = 's', iong = 's', iang = 'd', uang = 'd', en = 'f', eng = 'g',
            ang = 'h', an = 'j', ao = 'k', ai = 'l', ing = ';',
            ei = 'z', ie = 'x', iao = 'c', ui = 'v', ou = 'b', ['in'] = 'n', ian = 'm',
        },
    },
    -- 智能 ABC 双拼
    abc = {
        zero = {
            a = 'oa', o = 'oo', e = 'oe',
            ai = 'ol', an = 'oj', ao = 'ok', ei = 'oq', en = 'of', er = 'or', ou = 'ob',
            ang = 'oh', eng = 'og',
        },
        digraph = { zh = 'a', ch = 'e', sh = 'v' },
        final = {
            a = 'a', o = 'o', e = 'e', i = 'i', u = 'u', v = 'v',
            ei = 'q', ian = 'w', er = 'r', iu = 'r', iang = 't', uang = 't',
            ing = 'y', uo = 'o', uan = 'p', ong = 's', iong = 's',
            ia = 'd', ua = 'd', en = 'f', eng = 'g', ang = 'h', an = 'j',
            ao = 'k', ai = 'l', iao = 'z', ie = 'x', ['in'] = 'c', uai = 'c',
            ou = 'b', un = 'n', ue = 'm', ve = 'm', ui = 'm',
        },
    },
    -- 紫光双拼
    ziguang = {
        zero = {
            a = 'oa', o = 'oo', e = 'oe',
            ai = 'op', an = 'or', ao = 'oq', ei = 'ok', en = 'ow', er = 'oj', ou = 'oz',
            ang = 'os', eng = 'ot',
        },
        digraph = { zh = 'u', ch = 'a', sh = 'i' },
        final = {
            a = 'a', o = 'o', e = 'e', i = 'i', u = 'u', v = 'v',
            en = 'w', eng = 't', ['in'] = 'y', uai = 'y', uo = 'o', ai = 'p',
            iang = 'g', uang = 'g', ang = 's', ie = 'd', ian = 'f',
            ong = 'h', iong = 'h', er = 'j', iu = 'j', ei = 'k', uan = 'l',
            ing = ';', ou = 'z', ia = 'x', ua = 'x', iao = 'b',
            ue = 'n', ve = 'n', ui = 'n', un = 'm', ao = 'q', an = 'r',
        },
    },
    -- 拼音加加双拼
    jiajia = {
        zero = {
            a = 'aa', o = 'oo', e = 'ee',
            ai = 'ai', an = 'an', ao = 'ao', ei = 'ei', en = 'en', er = 'er', ou = 'ou',
            ang = 'ag', eng = 'et',
        },
        digraph = { zh = 'v', ch = 'u', sh = 'i' },
        final = {
            a = 'a', o = 'o', e = 'e', i = 'i', u = 'u', v = 'v',
            ing = 'q', er = 'q', ei = 'w', en = 'r', eng = 't', ong = 'y', iong = 'y',
            uo = 'o', ou = 'p', ai = 's', ao = 'd', an = 'f', ang = 'g',
            iang = 'h', uang = 'h', ian = 'j', iao = 'k', ['in'] = 'l',
            un = 'z', vn = 'z', ue = 'x', ve = 'x', uai = 'x', uan = 'c', van = 'c',
            ui = 'v', ia = 'b', ua = 'b', iu = 'n', ie = 'm',
        },
    },
}
PRESETS.zrm = PRESETS.double_pinyin

local function convert_with_preset(syl, preset)
    if preset.convert then
        return preset.convert(syl)
    end
    local z = preset.zero and preset.zero[syl]
    if z then return z end

    local head2 = syl:sub(1, 2)
    local initial = preset.digraph and preset.digraph[head2]
    local rest
    if initial then
        rest = syl:sub(3)
    else
        initial = syl:sub(1, 1)
        rest = syl:sub(2)
    end

    local mapped = preset.final and preset.final[rest]
    if mapped then
        return initial .. mapped
    end
    return syl
end

------------------------------------------------------------------------
-- 纯文本码表加载（支持 "字\t码1 码2"、"字=码1,码2"、"字 码" 等常见格式）
------------------------------------------------------------------------
local function resolve_file_path(path)
    if not path or #path == 0 then return nil end
    if path:sub(1, 1) == '/' or path:match('^%a:[/\\]') then
        return path
    end
    if rime_api and rime_api.get_user_data_dir then
        return rime_api.get_user_data_dir() .. '/' .. path
    end
    return path
end

local function load_txt_dict(path)
    local full_path = resolve_file_path(path)
    if not full_path then return nil end
    local f = io.open(full_path, 'r')
    if not f then return nil end

    local lines = {}
    local yaml_end_idx = nil
    for line in f:lines() do
        line = line:gsub('\r$', '')
        lines[#lines + 1] = line
        if line == '...' then
            yaml_end_idx = #lines
        end
    end
    f:close()

    local start_idx = yaml_end_idx and (yaml_end_idx + 1) or 1
    local map = {}
    for i = start_idx, #lines do
        local line = lines[i]
        if #line > 0 and line:sub(1, 1) ~= '#' then
            local char, codes = line:match('^([^\t=%s]+)[\t=%s]+(.+)$')
            if char and codes then
                -- 兼容 Rime dict.yaml 格式（去除第三列词频）
                local first_col = codes:match('^([^\t]+)')
                if first_col then
                    first_col = first_col:gsub(',', ' ')
                    if map[char] then
                        map[char] = map[char] .. ' ' .. first_col
                    else
                        map[char] = first_col
                    end
                end
            end
        end
    end
    return map
end

------------------------------------------------------------------------
-- 编码转换与格式化
------------------------------------------------------------------------
local function apply_projection(proj, str)
    if not proj then return str end
    local ok, res = pcall(function()
        return proj:apply(str, true)
    end)
    if ok and res and #res > 0 then
        return res
    end
    return str
end

local function transform_single_code(code, env)
    -- 1) 如果配置了自定义 code_format，先作用于原始码串
    if env.code_projection then
        code = apply_projection(env.code_projection, code)
        if not code or #code == 0 then return nil end
    end

    -- 2) 按部件拆分（如 radical_pinyin 的 "bao'pie'pie"）并转换每个部件
    if env.split_delimiter and #env.split_delimiter > 0 and code:find(env.split_delimiter, 1, true) then
        local parts = {}
        local pattern = '[^' .. env.split_delimiter:gsub('([%^%$%(%)%%%.%[%]%*%+%-%?])', '%%%1') .. ']+'
        for part in code:gmatch(pattern) do
            if env.algebra_projection then
                part = apply_projection(env.algebra_projection, part)
            elseif env.preset then
                part = convert_with_preset(part, env.preset)
            end
            parts[#parts + 1] = part
        end
        return table.concat(parts, env.part_separator)
    end

    -- 3) 单个编码（如单部件或纯形码如小鹤形码/虎码/墨奇/自然码辅码）
    if env.algebra_projection then
        return apply_projection(env.algebra_projection, code)
    elseif env.preset then
        return convert_with_preset(code, env.preset)
    end
    return code
end

local function lookup_raw_codes(ch, env)
    local chunks = {}
    if env.reverse_dbs then
        for _, db in ipairs(env.reverse_dbs) do
            local raw = db:lookup(ch)
            if raw and #raw > 0 then
                chunks[#chunks + 1] = raw
            end
        end
    end
    if env.txt_dicts then
        for _, tbl in ipairs(env.txt_dicts) do
            local raw = tbl[ch]
            if raw and #raw > 0 then
                chunks[#chunks + 1] = raw
            end
        end
    end
    if #chunks == 0 then return nil end
    return table.concat(chunks, ' ')
end

local function lookup_char_hint(ch, env)
    local cached = env.cache[ch]
    if cached ~= nil then
        return cached or nil
    end

    local raw = lookup_raw_codes(ch, env)
    if not raw or #raw == 0 then
        env.cache[ch] = false
        return nil
    end

    local seen = {}
    local list = {}
    for code in raw:gmatch('%S+') do
        local formatted = transform_single_code(code, env)
        if formatted and #formatted > 0 and not seen[formatted] then
            seen[formatted] = true
            list[#list + 1] = { text = formatted, len = #formatted, idx = #list + 1 }
        end
    end

    if #list == 0 then
        env.cache[ch] = false
        return nil
    end

    if env.sort_by_length then
        table.sort(list, function(a, b)
            if a.len ~= b.len then return a.len < b.len end
            return a.idx < b.idx
        end)
    end

    local out = {}
    local limit = env.max_codes > 0 and math.min(#list, env.max_codes) or #list
    for i = 1, limit do
        out[i] = list[i].text
    end

    local result = table.concat(out, env.code_separator)
    env.cache[ch] = result
    return result
end

local function build_candidate_hint(text, env)
    local chars = utf8_chars(text)
    local count = #chars
    if count == 0 then return nil end

    if env.scope == 'single' then
        if count ~= 1 then return nil end
        return lookup_char_hint(chars[1], env)
    elseif env.scope == 'first' then
        return lookup_char_hint(chars[1], env)
    elseif env.scope == 'all' then
        local results = {}
        for i = 1, count do
            local h = lookup_char_hint(chars[i], env)
            if h then
                results[#results + 1] = h
            end
        end
        if #results == 0 then return nil end
        return table.concat(results, env.word_separator)
    end
    return nil
end

------------------------------------------------------------------------
-- Rime Filter 生命周期
------------------------------------------------------------------------
local function read_string_list(config, key)
    local list = config:get_list(key)
    if not list or list.size == 0 then return nil end
    local res = {}
    for i = 0, list.size - 1 do
        local v = list:get_value_at(i)
        if v and v.value and #v.value > 0 then
            res[#res + 1] = v.value
        end
    end
    return #res > 0 and res or nil
end

local function load_schema_algebra(schema_name)
    if not schema_name or #schema_name == 0 or not Schema or not Projection then
        return nil
    end
    local ok, proj = pcall(function()
        local schema = Schema(schema_name)
        if not schema or not schema.config then return nil end
        local rules = schema.config:get_list('speller/algebra')
        if not rules or rules.size == 0 then return nil end
        local p = Projection()
        if p:load(rules) then
            return p
        end
        return nil
    end)
    if ok then return proj end
    return nil
end

function M.init(env)
    local config = env.engine.schema.config
    local ns = env.name_space:gsub('^%*', '')

    -- 开关名：设为 "always" 或留空字符串时始终开启
    env.option_name = config:get_string(ns .. '/option_name') or 'fuma_hint'

    -- 生效范围：single（仅单字）| first（单字及词组首字）| all（全字）
    env.scope = config:get_string(ns .. '/scope') or 'single'

    -- 展示样式
    env.max_codes = config:get_int(ns .. '/max_codes') or 2
    env.code_separator = config:get_string(ns .. '/code_separator') or '/'
    env.part_separator = config:get_string(ns .. '/part_separator')
    if env.part_separator == nil then env.part_separator = '·' end
    env.word_separator = config:get_string(ns .. '/word_separator') or ' '
    env.split_delimiter = config:get_string(ns .. '/split_delimiter')
    if env.split_delimiter == nil then env.split_delimiter = "'" end
    env.prefix = config:get_string(ns .. '/prefix') or ''
    env.suffix = config:get_string(ns .. '/suffix') or ''

    local sort_val = config:get_bool(ns .. '/sort_by_length')
    if sort_val == nil then
        env.sort_by_length = true
    else
        env.sort_by_length = sort_val
    end

    -- 生效的 segment tags（默认仅 abc）
    env.tags = read_string_list(config, ns .. '/tags') or { 'abc' }

    -- 加载 ReverseLookup 词库（支持 dictionaries 列表或单 dictionary，默认 radical_pinyin）
    local dict_names = read_string_list(config, ns .. '/dictionaries')
    if not dict_names then
        local single_dict = config:get_string(ns .. '/dictionary')
        if single_dict and #single_dict > 0 then
            dict_names = { single_dict }
        end
    end

    -- 加载纯文本辅码表（支持 dict_files 列表或单 dict_file）
    local txt_files = read_string_list(config, ns .. '/dict_files')
    if not txt_files then
        local single_file = config:get_string(ns .. '/dict_file')
        if single_file and #single_file > 0 then
            txt_files = { single_file }
        end
    end

    -- 如果用户既未指定 dictionary 也未指定 dict_file，默认尝试 radical_pinyin
    if not dict_names and not txt_files then
        dict_names = { 'radical_pinyin' }
    end

    env.reverse_dbs = {}
    if dict_names then
        for _, name in ipairs(dict_names) do
            local ok, db = pcall(ReverseLookup, name)
            if ok and db then
                env.reverse_dbs[#env.reverse_dbs + 1] = db
            end
        end
    end

    env.txt_dicts = {}
    if txt_files then
        for _, path in ipairs(txt_files) do
            local tbl = load_txt_dict(path)
            if tbl then
                env.txt_dicts[#env.txt_dicts + 1] = tbl
            end
        end
    end

    -- 自定义 code_format（Rime 标准 Projection 正则规则，如 xform/xlit/erase）
    local code_format = config:get_list(ns .. '/code_format')
    if code_format and code_format.size > 0 and Projection then
        local p = Projection()
        if p:load(code_format) then
            env.code_projection = p
        end
    end

    -- 拼写转换模式：
    --   auto（默认）：自动尝试加载对应 schema 的 speller/algebra（适合 radical_pinyin 全拼及各类双拼）；
    --                若无对应 schema 或无 algebra，则原样展示（适合小鹤形码/自然码/墨奇/虎码/五笔等纯形码）
    --   raw：强制原样展示，不做拼音转双拼
    --   flypy / double_pinyin / zrm / mspy / sogou / abc / ziguang / jiajia / pinyin：强制使用内置预设
    local speller_mode = config:get_string(ns .. '/speller_mode') or 'auto'
    local algebra_schema = config:get_string(ns .. '/algebra_schema')

    if speller_mode == 'raw' then
        env.algebra_projection = nil
        env.preset = nil
    elseif speller_mode == 'auto' then
        local target_schema = algebra_schema or (dict_names and dict_names[1])
        env.algebra_projection = load_schema_algebra(target_schema)
    else
        env.preset = PRESETS[speller_mode]
        if not env.preset and algebra_schema then
            env.algebra_projection = load_schema_algebra(algebra_schema)
        end
    end

    env.cache = {}
end

function M.tags_match(seg, env)
    if not env.tags then return true end
    for _, tag in ipairs(env.tags) do
        if (seg.has_tag and seg:has_tag(tag)) or (seg.tags and seg.tags[tag]) then
            return true
        end
    end
    return false
end

function M.func(input, env)
    local enabled = (env.option_name == 'always' or env.option_name == '')
        or env.engine.context:get_option(env.option_name)

    if not enabled or (#env.reverse_dbs == 0 and #env.txt_dicts == 0) then
        for cand in input:iter() do
            yield(cand)
        end
        return
    end

    for cand in input:iter() do
        local text = cand.text
        if text and #text > 0 then
            local hint = build_candidate_hint(text, env)
            if hint and #hint > 0 then
                local decorated = env.prefix .. hint .. env.suffix
                local new_comment = (cand.comment and #cand.comment > 0)
                    and (cand.comment .. ' ' .. decorated)
                    or decorated
                if cand.to_shadow_candidate then
                    cand = cand:to_shadow_candidate(cand.type, text, new_comment)
                else
                    cand.comment = new_comment
                end
            end
        end
        yield(cand)
    end
end

function M.fini(env)
    env.reverse_dbs = nil
    env.txt_dicts = nil
    env.code_projection = nil
    env.algebra_projection = nil
    env.cache = nil
end

return M
