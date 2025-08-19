%%----------------------------------------------------
%% 数据配置文件
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(package_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = package_data
        ,lua_name = package_data
        ,desc = "存储空间配置数据"
        ,source = "package_data.xml"
        ,target = "package_data.erl"
        ,inc = []
        ,callback = [
            {{get,"[]"}, cb_fun, handle, {get_tuple, ["格子开启"], [type,num], loss}}
            ,{{get_const,undefined}, cb_fun, handle, {get_fun, ["常量"], "get_const(~s) -> ~s; %% ~ts", [key, val, desc]}}
        ]
        ,callback_cli = [
              {backpack_cost, cb_fun_lua, handle, {key_val, [ "常量"], [key], all}}
              ,{backpack_use, cb_fun_lua, handle, {type_get_val, [ "格子开启"], [type,num], all}}
        ]
        ,sheet = [
            {["格子开启"], [
                    #f_column{type = kv, name = type, desc = "类型", kv_type=[{"背包",1}, {"仓库",2}, {"装备", 3}], primary = true, mod = all}
                    ,#f_column{type = int, name = num, desc = "次数", primary = true, mod = all}
                    ,#f_column{type = term, name = loss, desc = "消耗", mod = all, comment="{Bid,Num}"}
                ]}
            ,{["常量"], [
                    #f_column{type = atom, name = key, desc = "键", primary = true, mod = all}
                    ,#f_column{type = term, name = val, desc = "值", add_list_sign=false, mod = all}
                    ,#f_column{type = str, name = desc, desc = "描述", mod = all}
                ]}
        ]
    }.
