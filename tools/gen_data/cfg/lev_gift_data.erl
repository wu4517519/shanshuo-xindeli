%%----------------------------------------------------
%% 等级好礼数据配置文件
%% @author liwl
%%----------------------------------------------------
-module(lev_gift_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = lev_gift_data
        ,lua_name = lev_gift_data
        ,desc = "等级好礼配置数据"
        ,source = "lev_gift_data.xml"
        ,target = "lev_gift_data.erl"
        ,inc = ["common.hrl", "lev_gift.hrl"]
        ,callback = [
            {lev_list, cb_fun, handle, {tuple_list, ["奖励配置"], [id, lev]}}
            ,{get_award, cb_fun, handle, {get_tuple, ["奖励配置"], id, reward}}
            ,{get_max_count, cb_fun, handle, {get_tuple, ["奖励配置"], id, num}}
            ,{const, cb_fun, handle, {get_fun, ["常量表"], "const(~ts) -> ~ts; %% ~ts", [label, val, desc]}}
        ]
        ,callback_cli = [
            {level_welfare, cb_fun_lua, handle, {key_val, [ "奖励配置"], [id], all}}
        ]
        ,sheet = [
            {["奖励配置"],
                [
                    #f_column{desc = "编号", name = id, type = int, mod = all}
                    , #f_column{desc = "等级", name = lev, type = int, mod = all}
                    , #f_column{desc = "名称", name = name, type = bstr, mod = all}
                    , #f_column{desc = "免费奖励", name = reward, type = term, add_list_sign = false, width = 300, mod = all}
                    , #f_column{desc = "礼包总数", name = num, type = int, mod = all}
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
