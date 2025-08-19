%%%-------------------------------------------------------------------
%%% @author cloud
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created :2017-8-22
%%%-------------------------------------------------------------------
-module(recommend_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").

cfg() ->
    #data_cfg{
        name = recommend_data
        ,lua_name = recommend_data
        ,desc = "伙伴配置数据"
        ,source = "recommend_data.xml"
        ,target = "recommend_data.erl"
        ,inc = ["common.hrl"]
        ,callback = [
        ]
        ,callback_cli = [
           {recommond, cb_fun_lua, handle, {key_val, [ "阵容推荐"], id, all}}
        ]
        ,sheet = [
            {["阵容推荐"], [
                #f_column{type = int, name = id, desc = "阵容ID", mod = all}
                ,#f_column{type = bstr, name = name, desc = "阵容名称", mod = all}
                ,#f_column{type = int, name = name_1, desc = "英雄1", mod = all}
                ,#f_column{type = int, name = name_2, desc = "英雄2", mod = all}
                ,#f_column{type = int, name = name_3, desc = "英雄3", mod = all}
                ,#f_column{type = int, name = name_4, desc = "英雄4", mod = all}
                ,#f_column{type = int, name = name_5, desc = "英雄5", mod = all}
                ,#f_column{type = int, name = name_6, desc = "英雄6", mod = all}
                ,#f_column{type = bstr, name = desc, desc = "阵容简介", mod = client}
                ,#f_column{type = bstr, name = str, desc = "阵容分析", mod = client}
            ]}
        ]
    }.

