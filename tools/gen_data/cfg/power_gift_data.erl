%%----------------------------------------------------
%% 战力礼包数据配置文件
%% @author liwl
%%----------------------------------------------------
-module(power_gift_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = power_gift_data
        ,lua_name = power_gift_data
        ,desc = "战力礼包配置数据"
        ,source = "power_gift_data.xml"
        ,target = "power_gift_data.erl"
        ,inc = ["common.hrl", "power_gift.hrl"]
        ,callback = [
            {power_list, cb_fun, handle, {tuple_list, ["奖励配置"], [id, power]}}
            , {get, cb_fun, handle, {get_record, ["奖励配置"], id, new_map, all}}
            , {max_power, cb_fun, handle, {get_max, ["奖励配置"], power}}
            , {const, cb_fun, handle, {get_fun, ["常量表"], "const(~ts) -> ~ts; %% ~ts", [label, val, desc]}}
        ]
        ,callback_cli = [
          {power_welfare, cb_fun_lua, handle, {key_val, [ "奖励配置"], [id], all}}
        ]
        ,sheet = [
            {["奖励配置"],
             [
              #f_column{desc = "编号", name = id, type = int, mod = all}
              , #f_column{desc = "战力", name = power, type = int, mod = all}
              , #f_column{desc = "名称", name = name, type = bstr, mod = all}
              , #f_column{desc = "免费奖励", name = reward, type = term, add_list_sign = false, width = 300, comment = "奖励：[{物品id, 数量}]", mod = all}
              , #f_column{desc = "物品特效", name = effect_list, type = term, mod = client} 
            ]
            }
            , {["常量表"],
               [#f_column{desc = "常量名", type = term, name = label, add_list_sign = false}
                , #f_column{desc = "常量值", type = term, name = val, add_list_sign = false}
                , #f_column{desc = "描述", type = bstr, name = desc, mod = desc}
               ]
              }
        ]
    }.
