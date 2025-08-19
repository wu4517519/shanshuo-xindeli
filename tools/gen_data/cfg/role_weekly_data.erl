%%----------------------------------------------------
%% 周报配置文件
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(role_weekly_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = role_weekly_data
        ,lua_name = role_weekly_data
        ,desc = "周报数据"
        ,source = "role_weekly_data.xml"
        ,target = "role_weekly_data.erl"
        ,inc = []
        ,callback = [
            {{get_const, undefined}, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~ts) -> ~ts; %% ~ts", [key, val, desc]}}
            ,{limit_tag_list, cb_fun, handle, {tuple_list, ["保底标签配置"], [id, pro]}}
            ,{tag_list, cb_fun, handle, {tuple_list, ["标签配置"], [id, mapping_cond, is_spec]}}
            ,{get_tag_name, cb_fun, handle, {get_tuple, ["标签配置"], id, name}}
            ,{get_limit_tag_name, cb_fun, handle, {get_tuple, ["保底标签配置"], id, name}}
        ]
        ,callback_cli = [
        ]
        ,sheet = [
            {["常量配置"],
                 [#f_column{desc = "键", type = atom, name = key, primary = true, mod = all}
                 , #f_column{desc = "值", type = term, name = val, add_list_sign = false, mod = all}
                 , #f_column{desc = "描述", type = str, name = desc, mod = all}
                 ]}
             , {["标签配置"],
                [#f_column{desc = "标签ID", type = int, name = id, mod = all}
                 ,#f_column{desc = "匹配条件", type = term, name = mapping_cond, add_list_sign = false, mod = all}
                 , #f_column{desc = "标签名", type = str, name = name, mod = all}
                 , #f_column{desc = "描述", type = str, name = desc, mod = all}
                 , #f_column{desc = "是否特殊标签", type = int, name = is_spec, mod = all}
                ]}
            , {["保底标签配置"],
                [#f_column{desc = "标签ID", type = int, name = id, mod = all}
                , #f_column{desc = "标签名", type = str, name = name, mod = all}
                ,#f_column{type = int, name = pro, desc = "概率", mod = all}
                , #f_column{desc = "描述", type = str, name = desc, mod = all}
                ]}
        ]
    }.
