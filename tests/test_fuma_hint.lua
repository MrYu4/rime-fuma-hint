-- 单元测试：使用 luajit / lua 运行
-- 用法：luajit tests/test_fuma_hint.lua

package.path = './lua/?.lua;' .. package.path

local function assert_eq(actual, expected, msg)
    if actual ~= expected then
        error(string.format('ASSERT FAILED [%s]: expected %q, got %q', msg or '', tostring(expected), tostring(actual)), 2)
    end
end

-- Mock Rime globals
local mock_reverse_data = {}
function ReverseLookup(name)
    local data = mock_reverse_data[name]
    if not data then return nil end
    return {
        lookup = function(_, text)
            return data[text] or ''
        end,
    }
end

local function make_list(items)
    return {
        size = #items,
        get_value_at = function(_, idx)
            return { value = items[idx + 1] }
        end,
    }
end

local function make_config(tbl)
    return {
        get_string = function(_, k)
            local v = tbl[k]
            if type(v) == 'string' then return v end
            return nil
        end,
        get_int = function(_, k)
            local v = tbl[k]
            if type(v) == 'number' then return v end
            return nil
        end,
        get_bool = function(_, k)
            local v = tbl[k]
            if type(v) == 'boolean' then return v end
            return nil
        end,
        get_list = function(_, k)
            local v = tbl[k]
            if type(v) == 'table' then return make_list(v) end
            return nil
        end,
    }
end

local function make_cand(text, comment, ctype)
    local c = {
        text = text,
        comment = comment or '',
        type = ctype or 'phrase',
    }
    function c:to_shadow_candidate(t, txt, cmt)
        return make_cand(txt, cmt, t)
    end
    return c
end

local function run_filter(filter, env, cands)
    local out = {}
    _G.yield = function(cand)
        out[#out + 1] = cand
    end
    local input = {
        iter = function()
            local i = 0
            return function()
                i = i + 1
                return cands[i]
            end
        end,
    }
    filter.func(input, env)
    return out
end

local function make_env(cfg, options, ns)
    options = options or {}
    return {
        name_space = ns or '*fuma_hint',
        engine = {
            schema = { config = make_config(cfg) },
            context = {
                get_option = function(_, name)
                    return options[name] == true
                end,
            },
        },
    }
end

-- Mock Projection for code_format test
function Projection()
    local rules = {}
    return {
        load = function(_, list)
            for i = 0, list.size - 1 do
                rules[#rules + 1] = list:get_value_at(i).value
            end
            return true
        end,
        apply = function(_, str)
            local s = str
            for _, rule in ipairs(rules) do
                if rule == 'xform/^.*;//' then
                    s = s:gsub('^.*;', '')
                end
            end
            return s
        end,
    }
end

local fuma_hint = require('fuma_hint')

-- 准备模拟词典
mock_reverse_data.radical_pinyin = {
    ['无'] = "heng'you heng'heng'pie'gou",
    ['五'] = "heng'shu'zhe'heng",
    ['物'] = "niu'wu",
    ['误'] = "yan'wu",
    ['勿'] = "bao'pie'pie",
    ['国'] = "wei'yu kou'yu guo'yu",
    ['赢'] = "wang'kou'yue'bei'fan luo'bei",
    ['安'] = "bao'nv",
}

mock_reverse_data.tiger = {
    ['勿'] = 'rh rf',
    ['国'] = 'je',
}

mock_reverse_data.mixed_aux = {
    ['勿'] = 'wu;bp wu;pp',
}

-- Test 1: 开关关闭时不修改任何候选
do
    local env = make_env({
        ['fuma_hint/dictionary'] = 'radical_pinyin',
        ['fuma_hint/speller_mode'] = 'flypy',
    }, { fuma_hint = false })
    fuma_hint.init(env)
    local res = run_filter(fuma_hint, env, { make_cand('勿'), make_cand('请勿') })
    assert_eq(res[1].comment, '', 'disabled should not add hint')
    assert_eq(res[2].comment, '', 'disabled should not add hint to phrase')
    fuma_hint.fini(env)
end

-- Test 2: 小鹤双拼预设 + 单字模式 + 短码优先 + max_codes
do
    local env = make_env({
        ['fuma_hint/dictionary'] = 'radical_pinyin',
        ['fuma_hint/speller_mode'] = 'flypy',
        ['fuma_hint/max_codes'] = 2,
    }, { fuma_hint = true })
    fuma_hint.init(env)
    local res = run_filter(fuma_hint, env, {
        make_cand('无'),
        make_cand('五'),
        make_cand('物'),
        make_cand('误'),
        make_cand('勿'),
        make_cand('国'),
        make_cand('赢'),
        make_cand('请勿'),
        make_cand('勿', '已有注释'),
    })
    assert_eq(res[1].comment, 'hg·yz/hg·hg·pp·gz', '无')
    assert_eq(res[2].comment, 'hg·uu·ve·hg', '五')
    assert_eq(res[3].comment, 'nq·wu', '物')
    assert_eq(res[4].comment, 'yj·wu', '误')
    assert_eq(res[5].comment, 'bc·pp·pp', '勿')
    assert_eq(res[6].comment, 'ww·yu/kz·yu', '国 max_codes=2')
    assert_eq(res[7].comment, 'lo·bw/wh·kz·yt·bw·fj', '赢 sort_by_length')
    assert_eq(res[8].comment, '', 'single scope skips multi-char phrase')
    assert_eq(res[9].comment, '已有注释 bc·pp·pp', 'preserves existing comment')
    fuma_hint.fini(env)
end

-- Test 3: 多双拼预设（自然码 / 微软 / 全拼 / 拼音加加 / 智能ABC / 紫光）
do
    local expected_wu = {
        pinyin = 'bao·pie·pie',
        double_pinyin = 'bk·px·px',
        zrm = 'bk·px·px',
        mspy = 'bk·px·px',
        sogou = 'bk·px·px',
        abc = 'bk·px·px',
        ziguang = 'bq·pd·pd',
        jiajia = 'bd·pm·pm',
    }
    for mode, exp in pairs(expected_wu) do
        local env = make_env({
            ['fuma_hint/dictionary'] = 'radical_pinyin',
            ['fuma_hint/speller_mode'] = mode,
        }, { fuma_hint = true })
        fuma_hint.init(env)
        local res = run_filter(fuma_hint, env, { make_cand('勿') })
        assert_eq(res[1].comment, exp, 'preset ' .. mode)
        fuma_hint.fini(env)
    end
end

-- Test 4: 纯形码词典（raw 模式 + 保留原序 + 前后缀）
do
    local env = make_env({
        ['fuma_hint/dictionary'] = 'tiger',
        ['fuma_hint/speller_mode'] = 'raw',
        ['fuma_hint/sort_by_length'] = false,
        ['fuma_hint/prefix'] = '[',
        ['fuma_hint/suffix'] = ']',
    }, { fuma_hint = true })
    fuma_hint.init(env)
    local res = run_filter(fuma_hint, env, { make_cand('勿'), make_cand('国') })
    assert_eq(res[1].comment, '[rh/rf]', 'tiger raw')
    assert_eq(res[2].comment, '[je]', 'tiger single')
    fuma_hint.fini(env)
end

-- Test 5: code_format 提取音形混合编码
do
    local env = make_env({
        ['fuma_hint/dictionary'] = 'mixed_aux',
        ['fuma_hint/speller_mode'] = 'raw',
        ['fuma_hint/code_format'] = { 'xform/^.*;//' },
    }, { fuma_hint = true })
    fuma_hint.init(env)
    local res = run_filter(fuma_hint, env, { make_cand('勿') })
    assert_eq(res[1].comment, 'bp/pp', 'code_format extraction')
    fuma_hint.fini(env)
end

-- Test 6: 纯文本码表 dict_file（支持 YAML 头、=、逗号、Tab 词频）
do
    local tmp_path = '/tmp/test_fuma_aux_dict.txt'
    local f = assert(io.open(tmp_path, 'w'))
    f:write('---\nname: test\n...\n# comment\n勿=bp,pp\n国\tky\t999\n明\try\n')
    f:close()

    local env = make_env({
        ['fuma_hint/dict_file'] = tmp_path,
        ['fuma_hint/speller_mode'] = 'raw',
        ['fuma_hint/scope'] = 'all',
        ['fuma_hint/option_name'] = 'always',
    })
    fuma_hint.init(env)
    local res = run_filter(fuma_hint, env, { make_cand('勿'), make_cand('国明') })
    assert_eq(res[1].comment, 'bp/pp', 'txt dict = and comma')
    assert_eq(res[2].comment, 'ky ry', 'scope=all with txt dict')
    fuma_hint.fini(env)
    os.remove(tmp_path)
end

-- Test 7: scope = first 与 tags_match
do
    local env = make_env({
        ['fuma_hint/dictionary'] = 'radical_pinyin',
        ['fuma_hint/speller_mode'] = 'flypy',
        ['fuma_hint/scope'] = 'first',
        ['fuma_hint/part_separator'] = '',
    }, { fuma_hint = true })
    fuma_hint.init(env)
    local res = run_filter(fuma_hint, env, { make_cand('勿言') })
    assert_eq(res[1].comment, 'bcpppp', 'scope=first and compact part_separator')
    assert_eq(fuma_hint.tags_match({ has_tag = function(_, t) return t == 'abc' end }, env), true, 'tags_match abc')
    assert_eq(fuma_hint.tags_match({ has_tag = function(_, t) return t == 'calculator' end }, env), false, 'tags_match calculator')
    fuma_hint.fini(env)
end

print('ALL TESTS PASSED!')
