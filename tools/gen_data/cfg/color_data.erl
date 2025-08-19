%%----------------------------------------------------
%% 数据配置文件
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(color_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = color_data
        ,lua_name = color_data
        ,desc = "配置数据"
        ,source = "color_data.xml"
        ,target = "color_data.erl"
        ,inc = []
        ,callback = [
            {{get,1,"get(Color = <<$#:8, _Rest/binary>>) -> Color;\nget(_) -> <<\"#ffffff\">>."}, cb_fun, handle, {get_fun, ["游戏中颜色"], "get(~s) -> <<\"#~s\">>; %% ~s", [code, color, desc]}}
        ]
        ,callback_cli = [
            {game_color, cb_fun_lua, handle, {format, ["游戏中颜色"], "\t~s={color='#~s',desc='~ts'}", [code,color,desc]}}
            ,{color4, cb_fun_lua, handle, {format, ["颜色数据"], "\t[~s]=cc.c4b(~s,~s,~s,~s)", [id,color_r,color_g,color_b,color_a]}}
            ,{color3, cb_fun_lua, handle, {format, ["颜色数据"], "\t[~s]=cc.c3b(~s,~s,~s)", [id,color_r,color_g,color_b]}}
            ,{color_str, cb_fun_lua, handle, {format, ["颜色数据"], "\t[~s]='#~s'", [id,color]}}
        ]
        %% ,callback_js = [
        %%     {game_color, cb_fun_js, handle, {format, ["游戏中颜色"], "\t~s:{color:'#~s',desc:'~ts'}", [code,color,desc]}}
        %%     ,{color, cb_fun_js, handle, {format, ["颜色数据"], "\t~s:new cc.Color(~s,~s,~s)", [id,color_r,color_g,color_b]}}
        %%     ,{color16, cb_fun_js, handle, {format, ["颜色数据"], "\t~s:'#~s~s~s'", [id,{color_r,fun color16/1},{color_g,fun color16/1},{color_b,fun color16/1}]}}
        %% ]
        ,callback_json = [
            {game_color, cb_fun_json, handle, {format, ["游戏中颜色"], "\t\"~s\":{\"color\":\"#~s\",\"desc\":\"~ts\"}", [code,color,desc]}}
            ,{color16, cb_fun_json, handle, {format, ["颜色数据"], "\t\"~s\":\"#~s~s~s\"", [id,{color_r,fun color16/1},{color_g,fun color16/1},{color_b,fun color16/1}]}}
        ]
        ,sheet = [
            {["颜色数据"], [
                    #f_column{type = int, name = id, desc = "编号", primary = true, mod = all}
                    ,#f_column{type = bstr, name = color, desc = "色码", mod = all}
                    ,#f_column{type = bstr, name = color_r, desc = "编码R", mod = all}
                    ,#f_column{type = bstr, name = color_g, desc = "编码G", mod = all}
                    ,#f_column{type = bstr, name = color_b, desc = "编码B", mod = all}
                    ,#f_column{type = bstr, name = color_a, desc = "编码A", mod = all}
                    ,#f_column{type = bstr, name = doc, desc = "注释", mod = all}
                    ,#f_column{type = bstr, name = show, desc = "颜色预览", mod = desc}
                ]}
            ,{["游戏中颜色"], [
                    #f_column{type = atom, name = code, desc = "色码", primary = primary}
                    ,#f_column{type = atom, name = color, desc = "色码", mod = all}
                    ,#f_column{type = atom, name = desc, desc = "描述", mod = client}
                ]}
        ]
    }.

color16(F = #f_column{val_cli = [_,_,I]}) -> F#f_column{val_cli = ["0",I]};
color16(F = #f_column{val_cli = [_,_ | L]}) -> F#f_column{val_cli = L}.
