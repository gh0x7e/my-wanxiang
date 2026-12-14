--[[
    set_input_types_lx.lua —— 乱序双拼键位切换（my-wanxiang 定制版，改自官方 set_input_types.lua）

    命令：/lxsq /lx17 /lx20 /lx23 /lx26 /lxns /lxnl /lxsj /yjyh /pinyin，另 /zjf、/jjf 切辅助码；切换后需重新部署。
    改写范围：pro、mixedcode、reverse 的键位名；reverse 的笔画组；abbrev、phrase 的简码组（english 不随动）。
    不要在启用官方 set_schema / set_input_types 的同时启用本脚本。
]]

local function read_file(path)
    local f, err = io.open(path, "rb")
    if not f then return nil, err end

    local content, read_err = f:read("*a")
    local closed, close_err = f:close()
    if not content then return nil, read_err end
    if not closed then return nil, close_err end
    return content
end

local function write_file(path, content)
    local f, err = io.open(path, "wb")
    if not f then return false, err end

    local written, write_err = f:write(content)
    local closed, close_err = f:close()
    if not written or not closed then return false, write_err or close_err end
    return true
end

local function file_exists(path)
    local f = io.open(path, "rb")
    if f then
        f:close()
        return true
    end
    return false
end

local function get_scheme_info(env)
    local schema_id = env.engine.schema.schema_id or ""

    if schema_id == "wanxiang_pro" then
        return "pro", "wanxiang_pro.custom.yaml"
    end

    return nil, nil
end

-- 命令 → wanxiang_algebra_lx 里的键位方案名
local schema_map = {
    ["/lxsq"]   = "乱序十七",
    ["/lx17"]   = "十七优化",
    ["/lx20"]   = "乱序二十",
    ["/lx23"]   = "乱序二三",
    ["/lx26"]   = "乱序二六",
    ["/lxns"]   = "乱序廿四",
    ["/lxnl"]   = "乱序廿六",
    ["/lxsj"]   = "乱序手机",
    ["/yjyh"]   = "原键优化",
    ["/pinyin"] = "全拼",
}

-- 键位方案 → 简码组
local jian_map = {
    ["全拼"]     = "26jian",
    ["乱序十七"] = "lxsq",
    ["十七优化"] = "lx17",
    ["乱序二十"] = "lx20",
    ["乱序二三"] = "lx23",
    ["乱序二六"] = "26jian",
    ["乱序廿四"] = "lxns",
    ["乱序廿六"] = "26jian",
    ["乱序手机"] = "26jian",
    ["原键优化"] = "26jian",
}

-- 键位方案 → 反查笔画组（未列出的沿用 hupvn）
local stroke_group_by_scheme = {
    ["全拼"]     = "hspzn",
    ["乱序十七"] = "hslzy",
    ["十七优化"] = "hukvn",
    ["乱序二十"] = "hucvn",
}

-- 可被替换的方案名（含官方旧名，便于迁移遗留配置）
local schema_names = {
    "全拼",
    "乱序十七", "十七优化", "乱序二十", "乱序二三",
    "乱序二六", "乱序廿四", "乱序廿六", "乱序手机", "原键优化",
    "乱序17",
    "自然码", "小鹤双拼", "微软双拼", "搜狗双拼",
    "智能ABC", "紫光双拼", "拼音加加", "国标双拼",
    "自然龙", "汉心龙", "蓝天双拼", "首道双拼", "大牛双拼",
    "万象双拼",
}

-- 笔画组名（含官方旧名）
local stroke_names = {
    hspzn = true, hslzy = true, hukvn = true, hucvn = true, hupvn = true,
    hupvd = true, hspvd = true,
}

-- 简码组名（18/14jian 为官方遗留）
local jian_tokens = {
    lxsq = true, lx17 = true,
    ["26jian"] = true, ["18jian"] = true, ["14jian"] = true,
}

local old_jian = { "18jian", "14jian" }

-- 各文件改写的引用类型
local scheme_files = {
    ["wanxiang_pro.custom.yaml"]       = true,
    ["wanxiang_mixedcode.custom.yaml"] = true,
    ["wanxiang_reverse.custom.yaml"]   = true,
}
local stroke_files = {
    ["wanxiang_reverse.custom.yaml"] = true,
}
local jian_files = {
    ["wanxiang_abbrev.custom.yaml"] = true,
    ["wanxiang_phrase.custom.yaml"] = true,
}

local schema_name_set = {}
for _, value in ipairs(schema_names) do
    schema_name_set[value] = true
end

local function is_schema_name(name)
    return schema_name_set[name] == true
end

local function is_jian_token(name)
    return jian_tokens[name] or name:match("^lx%d+$") ~= nil
        or name == "lxns" or name == "lxnl"
end

local function stroke_group_of(schema)
    return stroke_group_by_scheme[schema] or "hupvn"
end

-- 内存内改写；返回改写后内容与命中的可切换规则数。
local function replace_schema_content(content, file_name, target_schema)
    local matched = 0
    local updated = content

    -- 旧引用迁移：wanxiang_algebra: → _lx
    updated = updated:gsub("wanxiang_algebra:", "wanxiang_algebra_lx:")

    -- 键位方案名
    if scheme_files[file_name] then
        updated = updated:gsub("(wanxiang_algebra_lx:/[^/%s#]+/)([^%s#/]+)", function(prefix, name)
            if is_schema_name(name) then
                matched = matched + 1
                return prefix .. target_schema
            end
            return prefix .. name
        end)
    end

    -- 笔画组
    if stroke_files[file_name] then
        updated = updated:gsub("(wanxiang_algebra_lx:/reverse/)([%w]+)", function(prefix, name)
            if stroke_names[name] then
                return prefix .. stroke_group_of(target_schema)
            end
            return prefix .. name
        end)
    end

    -- 简码组
    local jian = jian_map[target_schema]
    if jian_files[file_name] and jian then
        updated = updated:gsub("(\n[ \t]*%-[ \t]*wanxiang_algebra_lx:/)([%w]+)", function(prefix, name)
            if is_jian_token(name) then
                return prefix .. jian
            end
            return prefix .. name
        end)
    end

    -- 官方遗留的 18/14jian 组不存在，注释掉免报错
    if not jian_files[file_name] then
        for _, token in ipairs(old_jian) do
            updated = updated:gsub("(\n[ \t]*)(%-[ \t]*wanxiang_algebra_lx:/" .. token .. ")", "%1#%2")
        end
    end

    return updated, matched
end

-- 返回 changed / created / unchanged / no_rule；失败返回 nil 与原因。
local function update_schema_file(dest, source_path, file_name, target_schema, require_rule)
    local content, err = read_file(source_path or dest)
    if not content then return nil, "读取失败：" .. tostring(err) end

    local updated, matched = replace_schema_content(content, file_name, target_schema)
    if require_rule and matched == 0 then
        return nil, "主配置未找到可切换的输入方案规则"
    end
    if not source_path and updated == content then
        return matched > 0 and "unchanged" or "no_rule"
    end

    local ok, write_err = write_file(dest, updated)
    if not ok then return nil, "写入失败：" .. tostring(write_err) end
    return source_path and "created" or "changed"
end

-- 只改直接/间接辅助
local function replace_aux_content(content, target_aux)
    local matched = 0
    local updated = content:gsub("(%-+%s*wanxiang_algebra_lx:/[%w_]+/)([^%s#]+)", function(prefix, name)
        if name == "直接辅助" or name == "间接辅助" then
            matched = matched + 1
            return prefix .. target_aux
        end
        return prefix .. name
    end)
    return updated, matched
end

local function emit(seg, message)
    yield(Candidate("switch", seg.start, seg._end, message, ""))
end

-- 旧版 english 配置引用了已删除的 /english/ 组，归一为空补丁（每个进程只查一次）。
local english_checked = false
local function cleanup_english(user_dir)
    if english_checked then return false end

    local p = user_dir .. "/wanxiang_english.custom.yaml"
    if not file_exists(p) then
        english_checked = true
        return false
    end

    local content = read_file(p)
    if not content or not content:find("/english/", 1, true) then
        english_checked = true
        return false
    end
    english_checked = write_file(p, "patch: {}\n")
    return english_checked
end

local function translator(input, seg, env)
    local profile, main_file = get_scheme_info(env)
    if not profile then return end

    -- 先做纯内存的命令匹配，非命令击键直接返回，不碰 rime_api
    local target_schema = schema_map[input]
    local is_aux = input == "/zjf" or input == "/jjf"
    if not target_schema and not is_aux then return end

    local user_dir = rime_api.get_user_data_dir()

    -- 直接 / 间接辅助
    if is_aux then
        local target_aux = input == "/zjf" and "直接辅助" or "间接辅助"
        local p = user_dir .. "/" .. main_file
        if not file_exists(p) then
            emit(seg, "未找到当前配置，请先切换双拼方案")
            return
        end

        local content, read_err = read_file(p)
        if not content then
            emit(seg, "读取配置失败：" .. tostring(read_err))
            return
        end

        -- 迁移官方旧引用
        content = content:gsub("wanxiang_algebra:", "wanxiang_algebra_lx:")

        local updated, matched = replace_aux_content(content, target_aux)
        if matched == 0 then
            emit(seg, "当前配置未找到可切换的辅助码条目")
        elseif updated == content then
            emit(seg, "当前已是〔" .. target_aux .. "〕，无需重新部署")
        else
            local ok, write_err = write_file(p, updated)
            if not ok then
                emit(seg, "切换失败，写入配置出错：" .. tostring(write_err))
            else
                emit(seg, "当前方案已切换到〔" .. target_aux .. "〕，请重新部署")
            end
        end
        return
    end

    local shared_dir = rime_api.get_shared_data_dir()

    cleanup_english(user_dir)

    -- 主文件放最前：它必须具备可切换规则。
    local files = {
        main_file,
        "wanxiang_mixedcode.custom.yaml",
        "wanxiang_reverse.custom.yaml",
        "wanxiang_abbrev.custom.yaml",
        "wanxiang_phrase.custom.yaml",
    }

    local changed = 0
    local errors = {}
    local main_ok = false
    for _, name in ipairs(files) do
        local dest = user_dir .. "/" .. name
        local user_src = user_dir .. "/custom/" .. name
        local shared_src = shared_dir .. "/custom/" .. name
        local source_path = nil
        local status, err

        if file_exists(dest) then
            status, err = update_schema_file(dest, nil, name, target_schema, name == main_file)
        else
            if file_exists(user_src) then
                source_path = user_src
            elseif file_exists(shared_src) then
                source_path = shared_src
            end
            if source_path then
                status, err = update_schema_file(dest, source_path, name, target_schema, name == main_file)
            elseif name == main_file then
                err = "未找到主配置及其模板"
            end
        end

        if err then
            errors[#errors + 1] = name .. "（" .. err .. "）"
            if name == main_file then break end
        elseif status then
            if name == main_file then main_ok = true end
            if status == "changed" or status == "created" then
                changed = changed + 1
            end
        end
    end

    if not main_ok then
        emit(seg, "切换失败：" .. table.concat(errors, "；"))
    elseif #errors > 0 then
        emit(seg, "切换未全部完成，已更改 " .. changed .. " 个文件；失败：" .. table.concat(errors, "；"))
    elseif changed == 0 then
        emit(seg, "当前已是〔" .. target_schema .. "〕，配置无需修改或重新部署")
    else
        emit(seg, "已切换到〔" .. target_schema .. "〕，共更新或创建 " .. changed .. " 个文件，请手动重新部署")
    end
end

return translator
