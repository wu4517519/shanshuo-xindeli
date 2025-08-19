%%----------------------------------------------------
%% 数据配置文件
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(keywords_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = keywords_data
        ,lua_name = keywords_data
        ,desc = "配置数据"
        ,source = "keywords_data.xml"
        ,target = "keywords_data.erl"
        ,inc = []
        ,callback = [
            {list, cb_fun, handle, {list, ["敏感词", "特殊字符"], ",\n"}} %% 1,2,3
        ]
        ,callback_cli = [
        ]
        ,sheet = [
            {["敏感词", "特殊字符"], [
                    #f_column{type = str, name = word, desc = "敏感词", convert=false, replace = [{"\\", ""}, {"\"", ""}]}
                ]}
        ]
    }.
