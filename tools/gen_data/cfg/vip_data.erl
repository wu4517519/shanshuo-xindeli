
%%----------------------------------------------------
%% 数据配置文件
%% @author 
%%----------------------------------------------------
-module(vip_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = vip_data
        ,lua_name = vip_data
        ,desc = "VIP配置数据"
        ,source = "vip_data.xml"
        ,target = "vip_data.erl"
        ,inc = ["vip.hrl"]
        ,callback = [
            {get, cb_fun, handle, {get_record, ["DATA"], [label,lev], vip_data, all}}
            ,{{get_effect, undefined}, cb_fun, handle, {get_record, ["特权信息"], [label,lev], vip_effect_data, all}}
            ,{{get_const, undefined}, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~ts) -> ~ts; %% ~ts", [key, val, desc]}}
            ,{vip_list, cb_fun, handle, {tuple_list, ["DATA"], lev}}
        ]
        ,callback_cli = [
            {get_reward, cb_fun_lua, handle, {key_val, ["DATA"], [lev], all}}
            ,{get_vip_info, cb_fun_lua, handle, {key_val, ["特权信息"], [lev], [val]}}
            ,{get_vip_icon, cb_fun_lua, handle, {key_val, ["VIP图标"], [vip_lev], all}}
        ]
        ,sheet = [
            {["DATA"], [
                    #f_column{type = atom, name = label, desc = "标签", primary = true, mod = client}
                    ,#f_column{type = int, name = lev, desc = "VIP等级", primary = true, mod = all}
                    ,#f_column{type = int, name = gold, desc = "充值数量", mod = all}
                    ,#f_column{type = term, name = price, desc = "价格", mod = all}
                    ,#f_column{type = term, name = old_price, desc = "原价格", mod = all}
                    ,#f_column{type = term, name = items, desc = "奖励信息", mod = all}
                    ,#f_column{type = term, name = spe_reward, desc = "特殊奖励",mod = client}
                    ,#f_column{type = term, name = spe_desc, desc = "特权信息",mod = client}
                    ,#f_column{type = bstr, name = desc, desc = "标签描述", mod = client}
                    ,#f_column{type = term, name = ext_reward, desc = "额外赠送", mod = all}
                ]}
            ,{["特权信息"], [
                    #f_column{type = atom, name = label, desc = "标签", primary = true, mod = desc}
                    ,#f_column{type = int, name = lev, desc = "VIP等级", primary = true, mod = client}
                    ,#f_column{type = bstr, name = name, desc = "名称", mod = all}
                    ,#f_column{type = term, name = val, desc = "值", mod = all}
                    ,#f_column{type = bstr, name = desc, desc = "描述", mod = client}
                ]}
            ,{["VIP图标"], [
                    #f_column{type = int, name = vip_lev, desc = "VIP等级", primary = true, mod = client}
                    ,#f_column{type = int, name = fun_id, desc = "功能ID", mod = all}
                ]}
            ,{["常量配置"], [
                    #f_column{type = atom, name = key, desc = "键", primary = true}
                    ,#f_column{type = term, name = val, desc = "值", add_list_sign = false, mod = all}
                    ,#f_column{type = bstr, name = desc, desc = "描述", mod = client}
                ]}
        ]
    }.
