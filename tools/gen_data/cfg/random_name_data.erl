%%----------------------------------------------------
%% 数据配置文件
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(random_name_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = random_name_data
        ,lua_name = random_name_data
        ,desc = "配置数据"
        ,source = "random_name_data.xml"
        ,target = "random_name_data.erl"
        ,inc = ["common.hrl"]
        ,callback = [
            {list, cb_fun, handle, {tuple_type, ["DATA"], type, name}}
            ,{arena_list, cb_fun, handle, {tuple_type, ["竞技场名字"], type, name}}
        ]
        ,callback_cli = [
            {list, cb_fun_lua, handle, {type_val, ["DATA"], [type], [name, sex]}}
        ]
        ,sheet = [
            {["DATA", "竞技场名字"], [
                    #f_column{type = kv, name = sex, kv_type = [{"无限制", 0}, {"男", 1}, {"女", 2}], desc = "性别"}
                    ,#f_column{type = kv, name = type, desc = "类型", kv_type = [{"前缀", 1}, {"中间", 2}, {"后缀", 3}], mod = client}
                    ,#f_column{type = bstr, name = name, desc = "名", mod = client}
                ]}
        ]
    }.
