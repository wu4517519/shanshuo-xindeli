%%----------------------------------------------------
%% 数据配置文件
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(unit_other_part_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = unit_data
        ,lua_name = unit_data
        ,desc = "单位配置数据"
        ,source = "unit_other_part_data.xml"
        ,target = "unit_data.erl"
        ,inc = ["common.hrl", "unit.hrl", "attr.hrl"]
        ,callback = [
            {all_ids0, cb_fun, handle, {list, ["NPC", "ELEM"]}} %% 1,2,3
            ,{get, cb_fun, handle, {get_record, ["NPC", "ELEM"], bid, unit_data, all}} %% get_record(1) -> #record_name{};
            ,{get_attr_by_lev, cb_fun, handle, {get_fun, ["属性模型"], "get_attr_by_lev(~s, Lev) when Lev =< ~s ->
            #attr{atk = ~s
                 ,def = ~s
                 ,def_p = ~s
                 ,def_s = ~s
                 ,hp_max = ~s
                 ,speed = ~s
                 ,hit_rate = ~s
                 ,dodge_rate = ~s
                 ,crit_rate = ~s
                 ,crit_ratio = ~s
                 ,hit_magic = ~s
                 ,dodge_magic = ~s
                 ,dam = ~s
                 ,res = ~s
                 ,cure = ~s
                 ,be_cure = ~s};", [id, lev, atk, def, def_p, def_s, hp_max, speed, hit_rate, dodge_rate, crit_rate, crit_ratio, hit_magic, dodge_magic, dam, res, cure, be_cure]}}

        ]
        ,callback_cli = [
            {unit1, cb_fun_lua, handle, {val_str, ["NPC", "ELEM"], [bid], {mod,[all,client,monster,multi_wave]}}}
            , {button, cb_fun_lua, handle, {key_val, ["按钮配置"], [id], all}}
        ]
        ,callback_json = [
            {unit1, cb_fun_json, handle, {val, ["NPC", "ELEM"], [bid], {mod,[all,client,monster,multi_wave]}}}
        ]
        ,sheet = [
            {["NPC", "ELEM"], [
                    #f_column{type = int, name = bid, desc = "编号", primary = true, mod = all}
                    ,#f_column{type = bstr, name = name, desc = "名称", mod = all}
                    ,#f_column{type = int, name = career, desc = "职业", mod = all}
                    ,#f_column{type = kv, name = sex, desc = "性别", kv_type = sex, mod = all}
                    ,#f_column{type = int, name = lev, desc = "等级", mod = all}
                    ,#f_column{type = kv, name = type, desc = "类型", kv_type = unit_type, mod = server}
                    ,#f_column{type = kv, name = sub_type, desc = "类型(客)", kv_type = unit_type_cli, mod = client}
                    ,#f_column{type = kv, name = minor_type, desc = "逻辑类型", kv_type = [{"神界冒险",2},{"其他", 1}], mod = server}
                    ,#f_column{type = kv, name = lock, desc = "是否独占", kv_type = bool, mod = server}
                    ,#f_column{type = term, name = data, desc = "扩展字段", mod = server}
                    ,#f_column{type = term, name = args, desc = "客户端字段", mod = client}
                    ,#f_column{type = bstr, name = halo_id, desc = "光环", mod = client}
                    ,#f_column{type = bstr, name = body_id, desc = "资源ID", mod = client}
                    ,#f_column{type = term, name = talk, desc = "说话列表", mod = client}
                    ,#f_column{type = term, name = button, desc = "固定按钮", mod = client}
                    ,#f_column{type = int, name = model_size, desc = "模型大小", mod = client}
                    ,#f_column{type = kv, name = dir, desc = "场景朝向", kv_type = [{"右下", 4}, {"正下", 5}, {"左下", 6}], mod = client}
                    ,#f_column{type = kv, name = cli_create, desc = "客户端创建", kv_type = bool, mod = all}
            ]}
            , {["按钮配置"], [
                    #f_column{type = int, name = id, desc = "编号", primary = true, mod = client}
                    ,#f_column{type = bstr, name = name, desc = "名称", mod = client}
                    ,#f_column{type = int, name = type, desc = "类型", mod = client}
                    ,#f_column{type = int, name = priority, desc = "优先级", mod = client}
                    ,#f_column{type = kv, kv_type = bool, name = is_auto, desc = "是否自动", mod = client}
                    ,#f_column{type = term, name = ext, desc = "扩展参数", mod = client}
                    ,#f_column{type = term, name = condition, desc = "限制", mod = client}
                    ,#f_column{type = term, name = show_cond, desc = "显示限制", mod = client}
            ]}
            ,{["属性模型"], [
                #f_column{type = int, name = id, desc = "ID", mod = all}
                ,#f_column{type = int, name = lev, desc = "等级", mod = attr}
                ,#f_column{type = int, name = atk, desc = "攻击", mod = attr, val = "0"}
                ,#f_column{type = int, name = def, desc = "防御", mod = attr, val = "0"}
                ,#f_column{type = int, name = def_p, desc = "物理防御", mod = attr, val = "0"}
                ,#f_column{type = int, name = def_s, desc = "法术防御", mod = attr, val = "0"}
                ,#f_column{type = int, name = hp_max, desc = "气血上限", mod = attr, val = "0"}
                ,#f_column{type = int, name = speed, desc = "速度", mod = attr, val = "0"}
                ,#f_column{type = int, name = hit_rate, desc = "命中", mod = attr, val = "0"}
                ,#f_column{type = int, name = dodge_rate, desc = "闪避", mod = attr, val = "0"}
                ,#f_column{type = int, name = crit_rate, desc = "暴击", mod = attr, val = "0"}
                ,#f_column{type = int, name = crit_ratio, desc = "暴伤", mod = attr, val = "0"}
                ,#f_column{type = int, name = hit_magic, desc = "效果命中", mod = attr, val = "0"}
                ,#f_column{type = int, name = dodge_magic, desc = "效果闪避", mod = attr, val = "0"}
                ,#f_column{type = int, name = dam, desc = "易伤", mod = attr, val = "0"}
                ,#f_column{type = int, name = res, desc = "免伤", mod = attr, val = "0"}
                ,#f_column{type = int, name = cure, desc = "治疗提升", val = "0"}
                ,#f_column{type = int, name = be_cure, desc = "被治疗提升", val = "0"}
            ]}
        ]
    }.
