%%----------------------------------------------------
% 生成lua配置回调
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(cb_fun_lua).
-export([handle/4 ,to_lua_module/1, col_to_value/3, get_val/2]).

-include("common.hrl").
-include("data_config.hrl").
%%----------------------------------------
%% {get, cb_fun_lua, handle, {val, ["DATA"], [id], all}}
%% {get, cb_fun_lua, handle, {key_val, ["DATA"], [id], all}}
%% {get, cb_fun_lua, handle, {val_str, ["DATA"], [id], all}}
%% {get, cb_fun_lua, handle, {fun_val, ["DATA"], [id], all}}
%% {get, cb_fun_lua, handle, {fun_key_val, ["DATA"], [id], all}}
%% {list, cb_fun_lua, handle, {list_val, ["DATA"], [id]}}
%% {list, cb_fun_lua, handle, {type_val, ["DATA"], [type], [id]}}
%% {list, cb_fun_lua, handle, {type_get_val, ["DATA"], [type,id], [val]}}
%% {get, cb_fun_lua, handle, {format, ["DATA"], "~s={~s}", [id,code]}}
%% {get, cb_fun_lua, handle, {format, ["DATA"], fun(Row)-> "id=1" end}}
%% {get, cb_fun_lua, handle, {type_get_max, Sheets, KeyFields, Field}}
%% {get, cb_fun_lua, handle, {type_get_min, Sheets, KeyFields, Field}}
%% {get, cb_fun_lua, handle, {type_get_last_row, Sheets, KeyFields, ValFields}}
%% {get, cb_fun_lua, handle, {get_max, Sheets, Field}}
%% {get, cb_fun_lua, handle, {fun_format, Sheets, Str, ValFields}}

%% 获取指定工作区指定字段数据
handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {val, Sheets, KeyFields, ValFields}) ->
    NewSheetDatas = [{_, Cols, _} | _] = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                rows_to_term(lists:reverse(Rows), Label, KeyFields, ValFields, false, false, L)
        end,
        [],
        NewSheetDatas
    ),
    NewData = string:join(lists:reverse(Data), ",\n"),
    ModuleName = to_lua_module(LuaName),
    DS = lists:concat(["-- -------------------", Label, "_start-------------------\n"]),
    DE = lists:concat(["-- -------------------", Label, "_end---------------------\n"]),
    D1 = lists:concat(["Config.", ModuleName, ".data_", Label, "_length = ", length(Data), "\n"]),
    D2 = lists:concat(["Config.", ModuleName, ".data_", Label, "_cache = {}\nConfig.", ModuleName, ".data_", Label, " = function(key)\n\tif Config.", ModuleName, ".data_", Label, "_cache[key] == nil then\n\t\tlocal base = Config.", ModuleName, ".data_", Label, "_table[key]\n\t\tif not base then if DATA_DEBUG then print('(Config.",ModuleName,".data_",Label, "[..key..])data not found') end return end\n\t\tConfig.", ModuleName, ".data_", Label, "_cache[key] = ", build_arr_to_map(Cols, ValFields, "\t\t"), "\tend\n\treturn Config.", ModuleName, ".data_", Label, "_cache[key]" ," \nend\n"]),
    D3 = lists:concat(["Config.", ModuleName, ".data_", Label, "_table = {\n", NewData, "\n}\n"]),
    lists:concat([DS, D1, D2, D3, DE]);

%% 获取指定工作区指定字段数据
handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {key_val, Sheets, KeyFields, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                rows_to_term(lists:reverse(Rows), Label, KeyFields, ValFields, false, true, L)
        end,
        [],
        NewSheetDatas
    ),
    NewData = string:join(Data, ",\n"),
    ModuleName = to_lua_module(LuaName),
    DS = lists:concat(["-- -------------------", Label, "_start-------------------\n"]),
    DE = lists:concat(["-- -------------------", Label, "_end---------------------\n"]),
    D1 = lists:concat(["Config.", ModuleName, ".data_", Label, "_length = ", length(Data), "\n"]),
    D2 = lists:concat(["Config.", ModuleName, ".data_", Label, " = {\n", NewData, "\n}\n"]),
    D3 = get_data_func(ModuleName, Label),
    lists:concat([DS, D1, D2, D3, DE]);

%% 获取指定工作区指定字段数据
handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {format, Sheets, Fun}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                L1 = lists:filtermap(Fun, Rows),
                L ++ L1
        end,
        [],
        NewSheetDatas
    ),
    NewData = string:join(lists:reverse(Data), ",\n"),
    ModuleName = to_lua_module(LuaName),
    DS = lists:concat(["-- -------------------", Label, "_start-------------------\n"]),
    DE = lists:concat(["-- -------------------", Label, "_end---------------------\n"]),
    D1 = lists:concat(["Config.", ModuleName, ".data_", Label, "_length = ", length(Data), "\n"]),
    D2 = lists:concat(["Config.", ModuleName, ".data_", Label, " = {\n", NewData, "\n}\n"]),
    lists:concat([DS, D1, D2, DE]);

%% 获取指定工作区指定字段数据
handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {format, Sheets, Str, ValFields}) ->
    handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {format, Sheets, Str, ValFields, false});
handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {format, Sheets, Str, ValFields, Flag}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                format_rows(Rows, Str, ValFields, Flag, L)
        end,
        [],
        NewSheetDatas
    ),
    NewData = string:join(lists:reverse(Data), ",\n"),
    ModuleName = to_lua_module(LuaName),
    DS = lists:concat(["-- -------------------", Label, "_start-------------------\n"]),
    DE = lists:concat(["-- -------------------", Label, "_end---------------------\n"]),
    D1 = lists:concat(["Config.", ModuleName, ".data_", Label, "_length = ", length(Data), "\n"]),
    D2 = lists:concat(["Config.", ModuleName, ".data_", Label, " = {\n", NewData, "\n}\n"]),
    lists:concat([DS, D1, D2, DE]);

handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {fun_format, Sheets, Str, ValFields}) ->
    handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {fun_format, Sheets, Str, ValFields, true});
handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {fun_format, Sheets, Str, ValFields, Flag}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                format_rows(Rows, Str, ValFields, Flag, L)
        end,
        [],
        NewSheetDatas
    ),
    NewData = string:join(lists:reverse(Data), "\n"),
    ModuleName = to_lua_module(LuaName),
    DS = lists:concat(["-- -------------------", Label, "_start-------------------\n"]),
    DE = lists:concat(["-- -------------------", Label, "_end---------------------\n"]),
    D1 = lists:concat(["Config.", ModuleName, ".data_", Label, "_length = ", length(Data), "\n"]),
    D2 = lists:concat(["Config.", ModuleName, ".data_", Label, " = function(v)\n", NewData, "\nend\n"]),
    lists:concat([DS, D1, D2, DE]);

%% 获取指定工作区指定字段数据
handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {val_str, Sheets, KeyFields, ValFields}) ->
    NewSheetDatas = [{_, Cols, _} | _] = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                rows_to_term(lists:reverse(Rows), Label, KeyFields, ValFields, str, false, L)
        end,
        [],
        NewSheetDatas
    ),
    NewData = string:join(lists:reverse(Data), ",\n"),
    ModuleName = to_lua_module(LuaName),
    DS = lists:concat(["-- -------------------", Label, "_start-------------------\n"]),
    DE = lists:concat(["-- -------------------", Label, "_end---------------------\n"]),
    D1 = lists:concat(["Config.", ModuleName, ".data_", Label, "_length = ", length(Data), "\n"]),
    D2 = lists:concat(["Config.", ModuleName, ".data_", Label, "_cache = {}\nConfig.", ModuleName, ".data_", Label, " = function(key)\n\tif Config.", ModuleName, ".data_", Label, "_cache[key] == nil then\n\t\tlocal base = Config.", ModuleName, ".data_", Label, "_table[key]\n\t\tif not base then return end\n\t\tbase = loadstring(string.format('return %s',base))()\n\t\tif not base then return end\n\t\tConfig.", ModuleName, ".data_", Label, "_cache[key] = ", build_arr_to_map(Cols, ValFields, "\t\t"), "\tend\n\treturn Config.", ModuleName, ".data_", Label, "_cache[key]" ," \nend\n"]),
    D3 = lists:concat(["Config.", ModuleName, ".data_", Label, "_table = {\n", NewData, "\n}\n"]),
    lists:concat([DS, D1, D2, D3, DE]);

%% 获取指定工作区指定字段数据
handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {fun_val, Sheets, KeyFields, ValFields}) ->
    NewSheetDatas = [{_, Cols, _} | _] = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                rows_to_term(lists:reverse(Rows), Label, KeyFields, ValFields, true, false, L)
        end,
        [],
        NewSheetDatas
    ),
    NewData = string:join(lists:reverse(Data), "\n"),
    ModuleName = to_lua_module(LuaName),
    DS = lists:concat(["-- -------------------", Label, "_start-------------------\n"]),
    DE = lists:concat(["-- -------------------", Label, "_end---------------------\n"]),
    D1 = lists:concat(["Config.", ModuleName, ".data_", Label, "_length = ", length(Data), "\n"]),
    D2 = lists:concat(["Config.", ModuleName, ".data_", Label, "_cache = {} \n"]),
    D3 = lists:concat(["Config.", ModuleName, ".data_", Label, " = function(key)\n\tif Config.", ModuleName, ".data_", Label, "_cache[key] == nil then\n\t\tlocal base = Config.", ModuleName, ".data_", Label, "_fun(key)\n\t\tif not base then if DATA_DEBUG then print('(Config.",ModuleName,".data_",Label, "['..key..'])data not found') end return end\n\t\tConfig.", ModuleName, ".data_", Label, "_cache[key] = ", build_arr_to_map(Cols, ValFields, "\t\t"), "\n\tend\n\treturn Config.", ModuleName, ".data_", Label, "_cache[key] \nend\n"]),
    D4 = lists:concat(["Config.", ModuleName, ".data_", Label, "_fun = function(key)\n", NewData, "\nend\n"]),
    lists:concat([DS, D1, D2, D3, D4, DE]);

%% 获取指定工作区指定字段数据
handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {fun_key_val, Sheets, KeyFields, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                rows_to_term(lists:reverse(Rows), Label, KeyFields, ValFields, true, true, L)
        end,
        [],
        NewSheetDatas
    ),
    NewData = string:join(lists:reverse(Data), "\n"),
    ModuleName = to_lua_module(LuaName),
    DS = lists:concat(["-- -------------------", Label, "_start-------------------\n"]),
    DE = lists:concat(["-- -------------------", Label, "_end---------------------\n"]),
    D1 = lists:concat(["Config.", ModuleName, ".data_", Label, "_length = ", length(Data), "\n"]),
    D2 = lists:concat(["Config.", ModuleName, ".data_", Label, "_cache = {} \n"]),
    D3 = lists:concat(["Config.", ModuleName, ".data_", Label, " = function(key)\n\tif Config.", ModuleName, ".data_", Label, "_cache[key] == nil then\n\t\tlocal data = Config.", ModuleName, ".data_fun_", Label, "(key)\n\t\t if data == nil then if DATA_DEBUG then print('(Config.",ModuleName,".data_",Label, "['..key..'])data not found') end return end\n\t\tConfig.", ModuleName, ".data_", Label, "_cache[key] = data\n\tend\n\treturn Config.", ModuleName, ".data_", Label, "_cache[key] \nend\n"]),
    D4 = lists:concat(["Config.", ModuleName, ".data_fun_", Label, " = function(key)\n", NewData, "\nend\n"]),
    lists:concat([DS, D1, D2, D3, D4, DE]);

handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {list_val, Sheets, ValFields}) ->
    handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {list_val, Sheets, ValFields, true});
handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {list_val, Sheets, ValFields, IsKV}) when is_boolean(IsKV) ->
    handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {list_val, Sheets, ValFields, IsKV, true});
handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {list_val, Sheets, ValFields, IsKV, Repeat}) when is_boolean(IsKV) andalso is_boolean(Repeat) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                list_rows_to_term(Rows, Label, [], ValFields, IsKV, Repeat, L)
        end,
        [],
        NewSheetDatas
    ),
    NewData = string:join(lists:reverse(Data), ",\n"),
    ModuleName = to_lua_module(LuaName),
    DS = lists:concat(["-- -------------------", Label, "_start-------------------\n"]),
    DE = lists:concat(["-- -------------------", Label, "_end---------------------\n"]),
    D1 = lists:concat(["Config.", ModuleName, ".data_", Label, "_length = ", length(Data), "\n"]),
    D2 = lists:concat(["Config.", ModuleName, ".data_", Label, " = {\n", NewData, "\n}\n"]),
    lists:concat([DS, D1, D2, DE]);

handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {list_val, Sheets, KeyFields, ValFields}) ->
    handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {list_val, Sheets, KeyFields, ValFields, true});
handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {list_val, Sheets, KeyFields, ValFields, IsKV}) ->
    handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {list_val, Sheets, KeyFields, ValFields, IsKV, true});
handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {list_val, Sheets, KeyFields, ValFields, IsKV, Repeat}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    L1 = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                list_rows_to_term(Rows, Label, KeyFields, ValFields, IsKV, Repeat, L)
        end,
        [],
        NewSheetDatas
    ),
    Data = list_rows_to_term_ret(L1),
    NewData = string:join(lists:reverse(Data), ",\n"),
    ModuleName = to_lua_module(LuaName),
    DS = lists:concat(["-- -------------------", Label, "_start-------------------\n"]),
    DE = lists:concat(["-- -------------------", Label, "_end---------------------\n"]),
    D1 = lists:concat(["Config.", ModuleName, ".data_", Label, "_length = ", length(Data), "\n"]),
    D2 = lists:concat(["Config.", ModuleName, ".data_", Label, " = {\n", NewData, "\n}\n"]),
    lists:concat([DS, D1, D2, DE]);

handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {type_val, Sheets, KeyFields, ValFields}) ->
    handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {type_val, Sheets, KeyFields, [], ValFields});
handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {type_val, Sheets, KeyFields, NormalFields, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    L1 = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                rows_split_type(lists:reverse(Rows), KeyFields ++ NormalFields, L)
        end,
        [],
        NewSheetDatas
    ),
    Data = rows_split_type_to_lua(L1, KeyFields, NormalFields, ValFields, true, "\t", ""),
    ModuleName = to_lua_module(LuaName),
    DS = lists:concat(["-- -------------------", Label, "_start-------------------\n"]),
    DE = lists:concat(["-- -------------------", Label, "_end---------------------\n"]),
    D1 = lists:concat(["Config.", ModuleName, ".data_", Label, "_length = ", length(L1), "\n"]),
    D2 = lists:concat(["Config.", ModuleName, ".data_", Label, " = ", Data, "\n"]),
    lists:concat([DS, D1, D2, DE]);

handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {type_get_val, Sheets, KeyFields, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    L1 = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                rows_split_type(Rows, KeyFields, L)
        end,
        [],
        NewSheetDatas
    ),
    Data = rows_split_type_to_lua2(L1, KeyFields, ValFields, true, "\t", ""),
    ModuleName = to_lua_module(LuaName),
    DS = lists:concat(["-- -------------------", Label, "_start-------------------\n"]),
    DE = lists:concat(["-- -------------------", Label, "_end---------------------\n"]),
    D1 = lists:concat(["Config.", ModuleName, ".data_", Label, "_length = ", length(L1), "\n"]),
    D2 = lists:concat(["Config.", ModuleName, ".data_", Label, " = ", Data, "\n"]),
    lists:concat([DS, D1, D2, DE]);

handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {type_get_max, Sheets, KeyFields, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    L1 = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                rows_split_type(Rows, KeyFields, L)
        end,
        [],
        NewSheetDatas
    ),
    Data = rows_split_type_to_lua2(L1, KeyFields, ValFields, max, "\t", ""),
    ModuleName = to_lua_module(LuaName),
    DS = lists:concat(["-- -------------------", Label, "_start-------------------\n"]),
    DE = lists:concat(["-- -------------------", Label, "_end---------------------\n"]),
    D1 = lists:concat(["Config.", ModuleName, ".data_", Label, "_length = ", length(L1), "\n"]),
    D2 = lists:concat(["Config.", ModuleName, ".data_", Label, " = ", Data, "\n"]),
    lists:concat([DS, D1, D2, DE]);

handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {type_get_min, Sheets, KeyFields, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    L1 = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                rows_split_type(Rows, KeyFields, L)
        end,
        [],
        NewSheetDatas
    ),
    Data = rows_split_type_to_lua2(L1, KeyFields, ValFields, min, "\t", ""),
    ModuleName = to_lua_module(LuaName),
    DS = lists:concat(["-- -------------------", Label, "_start-------------------\n"]),
    DE = lists:concat(["-- -------------------", Label, "_end---------------------\n"]),
    D1 = lists:concat(["Config.", ModuleName, ".data_", Label, "_length = ", length(L1), "\n"]),
    D2 = lists:concat(["Config.", ModuleName, ".data_", Label, " = ", Data, "\n"]),
    lists:concat([DS, D1, D2, DE]);

handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {type_get_last_row, Sheets, KeyFields, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    L1 = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                rows_split_type(Rows, KeyFields, L)
        end,
        [],
        NewSheetDatas
    ),
    Data = rows_split_type_to_lua2(L1, KeyFields, ValFields, last_row, "\t", ""),
    ModuleName = to_lua_module(LuaName),
    DS = lists:concat(["-- -------------------", Label, "_start-------------------\n"]),
    DE = lists:concat(["-- -------------------", Label, "_end---------------------\n"]),
    D1 = lists:concat(["Config.", ModuleName, ".data_", Label, "_length = ", length(L1), "\n"]),
    D2 = lists:concat(["Config.", ModuleName, ".data_", Label, " = ", Data, "\n"]),
    lists:concat([DS, D1, D2, DE]);

%% 获取kv
handle(#data_cfg{lua_name = LuaName}, _SheetDatas, Label, {kv, KVType}) ->
    ModuleName = to_lua_module(LuaName),
    List = gen_data_lib:kv(KVType),
    Data = [?S("\t[~w] = \"~ts\",\n", [V, unicode:characters_to_binary(K)]) || {K,V} <- List],
    lists:concat(["Config.", ModuleName, ".data_", Label, " = {\n", string:join(Data, ""), "}\n"]);

%% 取指定列最大值
handle(#data_cfg{lua_name = LuaName}, SheetDatas, Label, {get_max, Sheets, Field}) ->
    ModuleName = to_lua_module(LuaName),
    AllRows = lists:concat([Rows || {SheetName, _Cols, Rows} <- SheetDatas, (Sheets =:= all orelse lists:member(SheetName, Sheets))]),
    MaxVal = lists:max([0 | [util:to_integer(get_val(Field, Row)) || Row <- AllRows]]),
    Max = util:to_list(MaxVal),
    lists:concat(["Config.", ModuleName, ".data_", Label, "_max = ", Max, "\n"]);

handle(_DataCfg, _SheetDatas, _Label, _Args) -> %% 配置不到
    ?P("匹配不到相关处理方法：~w~n", [_Args]),
    error.

%% 转换成变量名
to_lua_module(LuaName) ->
    DataList = string:tokens(atom_to_list(LuaName), "_"),
    to_lua_module(DataList, []).
to_lua_module([], DataList) -> list_to_atom(lists:concat(lists:reverse(DataList)));
to_lua_module([Data | T], DataList) ->
    [H | Data1] = Data,
    NewH = string:to_upper(H),
    NewData = [NewH | Data1],
    to_lua_module(T, [NewData | DataList]).

%% 增加获取数据方法
get_data_func(LuaName, Label) ->
    lists:concat(["Config.", LuaName, ".data_", Label, "_fun = function(key)\n\tlocal data=Config."
    , LuaName, ".data_", Label, "[key]\n\tif DATA_DEBUG and data == nil then\n\t\tprint('(Config."
    , LuaName, ".data_", Label, "['..key..'])not found') return\n\tend\n\treturn data\nend\n"]).

%%----------------------------------------
%% 内部方法
%%----------------------------------------

%% 把一行数据转换成 Label(Field) -> {KeyFields};
rows_to_term([], _Label, _KeyFields, _ValFields, _IsFun, _IsKV, L) -> L;
rows_to_term([Row | T], Label, KeyFields, ValFields, IsFun, IsKV, L) ->
    KeyTuple = row_to_key(KeyFields, Row),
    case row_to_value(ValFields, IsKV, Row) of
        "val_not_exist" ->
            rows_to_term(T, Label, KeyFields, ValFields, IsFun, IsKV, L);
        ValTuple when IsFun =:= true ->
            S = lists:concat(["if key == ", KeyTuple, " then return ", ValTuple, " end"]),
            rows_to_term(T, Label, KeyFields, ValFields, IsFun, IsKV, [S | L]);
        ValTuple ->
            S = case KeyTuple of
                [] ->
                    lists:concat(["\t", ValTuple]);
                _ when IsFun =:= str ->
                    lists:concat(["\t[", KeyTuple, "] = [[", ValTuple, "]]"]);
                _ ->
                    lists:concat(["\t[", KeyTuple, "] = ", ValTuple])
            end,
            rows_to_term(T, Label, KeyFields, ValFields, IsFun, IsKV, [S | L])
    end.

list_rows_to_term([], _Label, _KeyFields, _ValFields, _IsKV, _Repeat, L) ->
    L;
list_rows_to_term([Row | T], Label, KeyFields, ValFields, IsKV, Repeat, L) ->
    KeyTuple = row_to_key(KeyFields, Row),
    case row_to_value(ValFields, IsKV, Row) of
        "val_not_exist" ->
            list_rows_to_term(T, Label, KeyFields, ValFields, IsKV, Repeat, L);
        ValTuple when KeyFields =:= [] andalso Repeat =:= false ->
            L1 = lists:delete(ValTuple, L),
            list_rows_to_term(T, Label, KeyFields, ValFields, IsKV, Repeat, [ValTuple | L1]);
        ValTuple when KeyFields =:= [] ->
            list_rows_to_term(T, Label, KeyFields, ValFields, IsKV, Repeat, [ValTuple | L]);
        ValTuple ->
            NewL = case lists:keyfind(KeyTuple, 1, L) of
                {_, ValList} when Repeat =:= false ->
                    ValList1 = lists:delete(ValTuple, ValList),
                    lists:keyreplace(KeyTuple, 1, L, {KeyTuple, [ValTuple | ValList1]});
                {_, ValList} ->
                    lists:keyreplace(KeyTuple, 1, L, {KeyTuple, [ValTuple | ValList]});
                _ ->
                    [{KeyTuple, [ValTuple]} | L]
            end,
            list_rows_to_term(T, Label, KeyFields, ValFields, IsKV, Repeat, NewL)
    end.

list_rows_to_term_ret(L) ->
    L1 = lists:reverse(L),
    Fun = fun({[], ValTuple}, L2) ->
            S = lists:concat(["\t", string:join(ValTuple, ", ")]),
            [S | L2];
        ({KeyTuple, ValTuple}, L2) ->
            S = lists:concat(["\t[", KeyTuple, "] = ", "{", string:join(ValTuple, ", "), "}"]),
            [S | L2]
    end,
    lists:foldl(Fun, [], L1).

%% 数据分组
rows_split_type([], _KeyFields, L) ->
    L;
rows_split_type([Row | T], KeyFields, L) ->
    NewL = do_rows_split_type(KeyFields, Row, L),
    rows_split_type(T, KeyFields, NewL).
do_rows_split_type([], Row, L) ->
    [Row | L];
do_rows_split_type([Field | T], Row, L) ->
    Val = get_val(Field, Row),
    case lists:keyfind(Val, 1, L) of
        false -> [{Val, do_rows_split_type(T, Row, [])} | L];
        {_, L1} -> lists:keyreplace(Val, 1, L, {Val, do_rows_split_type(T, Row, L1)})
    end.
rows_split_type_to_lua([], _KeyFields, _NormalFields, _ValFields, _IsKV, [_ | SpaceStr], S) ->
    "{\n" ++ S ++ SpaceStr ++ "}";
rows_split_type_to_lua([{Val, L1} | T], KeyFields = [_], NormalFields, ValFields, IsKV, SpaceStr, S) ->
    RowStrL = case NormalFields of 
        [] -> [row_to_value(ValFields, IsKV, Row) || Row <- L1];
        _ -> rows_split_type_to_lua_(L1, NormalFields, ValFields, IsKV, [])
    end,
    RowStr = string:join(RowStrL, ",\n\t" ++ SpaceStr),
    S1 = SpaceStr ++ "[" ++ util:to_list(Val) ++ "] = {" ++ RowStr ++ "\n" ++ SpaceStr ++ "},\n",
    rows_split_type_to_lua(T, KeyFields, NormalFields, ValFields, IsKV, SpaceStr, S1 ++ S);
rows_split_type_to_lua([{Val, L1} | T], KeyFields = [_ | KeyT], NormalFields, ValFields, IsKV, SpaceStr, S) ->
    S1 = SpaceStr ++ "[" ++ util:to_list(Val) ++ "] = " ++ rows_split_type_to_lua(L1, KeyT, NormalFields, ValFields, IsKV, SpaceStr ++ "\t", "") ++ ",\n",
    rows_split_type_to_lua(T, KeyFields, NormalFields, ValFields, IsKV, SpaceStr, S1 ++ S).

rows_split_type_to_lua_([], _NormalValFields, _ValFields, _IsKV, L) ->
    L;
rows_split_type_to_lua_([{_Val, L1} | T], NormalFields, ValFields, IsKV, L) ->
    NewL = rows_split_type_to_lua_(L1, NormalFields, ValFields, IsKV, L),
    rows_split_type_to_lua_(T, NormalFields, ValFields, IsKV, NewL);
rows_split_type_to_lua_(Rows, NormalFields, ValFields, IsKV, L) ->
    [Row | _] = Rows,
    RowStrL = [row_to_value(ValFields, IsKV, Row1) || Row1 <- Rows],
    RowStr = string:join(RowStrL, ", "),
    S = "{" ++ row_to_value(NormalFields, IsKV, Row) ++ ",{" ++ RowStr ++ "}}",
    [S | L].

rows_split_type_to_lua2([], _KeyFields, _ValFields, _IsKV, [_ | SpaceStr], S) ->
    "{\n" ++ S ++ SpaceStr ++ "}";
rows_split_type_to_lua2([{Val, L1} | T], KeyFields = [_], ValField, IsKV = max, SpaceStr, S) ->
    MaxVal = lists:max([util:to_integer(get_val(ValField, Row)) || Row <- L1]),
    S1 = SpaceStr ++ "[" ++ to_key(util:to_list(Val)) ++ "] = " ++ util:to_list(MaxVal)   ++ ",\n",
    rows_split_type_to_lua2(T, KeyFields, ValField, IsKV, SpaceStr, S1 ++ S);
rows_split_type_to_lua2([{Val, L1} | T], KeyFields = [_], ValField, IsKV = min, SpaceStr, S) ->
    MaxVal = lists:min([util:to_integer(get_val(ValField, Row)) || Row <- L1]),
    S1 = SpaceStr ++ "[" ++ to_key(util:to_list(Val)) ++ "] = " ++ util:to_list(MaxVal)   ++ ",\n",
    rows_split_type_to_lua2(T, KeyFields, ValField, IsKV, SpaceStr, S1 ++ S);
rows_split_type_to_lua2([{Val, L1} | T], KeyFields = [_], ValFields, IsKV = last_row, SpaceStr, S) ->
    [Row | _] = L1,
    S1 = SpaceStr ++ "[" ++ to_key(util:to_list(Val)) ++ "] = " ++ row_to_value(ValFields, true, Row) ++ ",\n",
    rows_split_type_to_lua2(T, KeyFields, ValFields, IsKV, SpaceStr, S1 ++ S);
rows_split_type_to_lua2([{Val, L1} | T], KeyFields = [_], ValFields, IsKV, SpaceStr, S) ->
    RowStrL = [row_to_value(ValFields, IsKV, Row) || Row <- L1],
    RowStr = string:join(RowStrL, ",\n\t" ++ SpaceStr),
    S1 = SpaceStr ++ "[" ++ to_key(util:to_list(Val)) ++ "] = " ++ RowStr   ++ ",\n",
    rows_split_type_to_lua2(T, KeyFields, ValFields, IsKV, SpaceStr, S1 ++ S);
rows_split_type_to_lua2([{Val, L1} | T], KeyFields = [_ | KeyT], ValFields, IsKV, SpaceStr, S) ->
    S1 = SpaceStr ++ "[" ++ to_key(util:to_list(Val)) ++ "] = " ++ rows_split_type_to_lua2(L1, KeyT, ValFields, IsKV, SpaceStr ++ "\t", "") ++ ",\n",
    rows_split_type_to_lua2(T, KeyFields, ValFields, IsKV, SpaceStr, S1 ++ S).

to_key(V = [$" | _]) -> V;
to_key(V = [$' | _]) -> V;
to_key(V) ->
    case catch list_to_integer(V) of 
        N when is_integer(N) -> V;
        _ -> "'" ++ V ++ "'" 
    end.

%% 获取键值
row_to_key(KeyFields, Row) when is_list(KeyFields) ->
    NewRow = [do_row_to_key(Key, Row) || Key <- KeyFields],
    merge_to_key(NewRow);
row_to_key(KeyFields, Row) ->
    row_to_key([KeyFields], Row).

%% 合并键值
merge_to_key([K]) when is_integer(K) -> K;
merge_to_key([K]) -> ?S("\"~s\"", [util:to_list(K)]);
merge_to_key([]) -> [];
merge_to_key(Ks) ->
    NewKs = [util:to_list(K) || K <- Ks],
    lists:concat(["\"", string:join(NewKs, "_"), "\""]).

%% 自定义格式化
format_rows([], _Str, _ValFields, _Flag, L) ->
    L;
format_rows([Row | T], Str, ValFields, Flag, L) ->
    ValFields0 = case ValFields of
        all -> [Name || #f_column{name = Name, mod = Mod} <- Row, (Mod =:= all orelse Mod =:= client)];
        {mod,Mods} -> [Name || #f_column{name = Name, mod = Mod} <- Row, lists:member(Mod, Mods)];
        _ -> ValFields
    end,
    Args = case Flag of 
        true -> [row_to_value(F, true,Row) || F <- ValFields0];
        _ -> [util:to_list(get_val(F, Row)) || F <- ValFields0]
    end,
    S = ?S(Str, Args),
    format_rows(T, Str, ValFields0, Flag, [S | L]).

%% 获取键值
do_row_to_key(Field, Row) ->
    get_val(Field, Row).

%% 把一行数据转换成 {Fields} | [Fields]
row_to_value(all, IsKV, Row) ->
    Fields = [Name || #f_column{name = Name, mod = Mod} <- Row, (Mod =:= all orelse Mod =:= client)],
    NewRow = [do_row_to_value(Field, IsKV, Row) || Field <- Fields],
    lists:concat(["{", string:join(NewRow, ", "), "}"]);
row_to_value({mod, Mods}, IsKV, Row) ->
    Fields = [Name || #f_column{name = Name, mod = Mod} <- Row, lists:member(Mod, Mods)],
    NewRow = [do_row_to_value(Field, IsKV, Row) || Field <- Fields],
    lists:concat(["{", string:join(NewRow, ", "), "}"]);
row_to_value(Field, _IsKV, Row) when is_atom(Field) ->
    do_row_to_value(Field, false, Row);
row_to_value(Fields, IsKV, Row) ->
    NewRow = [do_row_to_value(Field, IsKV, Row) || Field <- Fields],
    lists:concat(["{", string:join(NewRow, ", "), "}"]).

do_row_to_value(Field, IsKV, Row) ->
    F = get_col(Field, Row),
    col_to_value(Field, IsKV, F).
col_to_value(Field, true, #f_column{type = str, add_list_sign = false, val_cli = Val}) ->
    lists:concat([Field, "=", merge_same_val(["[[", util:to_list(Val), "]]"])]);
col_to_value(Field, true, #f_column{type = bstr, add_list_sign = false, val_cli = Val}) ->
    lists:concat([Field, "=", merge_same_val(["[[", util:to_list(Val), "]]"])]);
col_to_value(Field, true, #f_column{type = str, val_cli = Val}) ->
    lists:concat([Field, "=", merge_same_val(["\"", util:to_list(Val), "\""])]);
col_to_value(Field, true, #f_column{type = bstr, val_cli = Val}) ->
    lists:concat([Field, "=", merge_same_val(["\"", util:to_list(Val), "\""])]);
col_to_value(Field, true, #f_column{type = atom, val_cli = Val}) ->
    lists:concat([Field, "=\"", util:to_list(Val), "\""]);
col_to_value(Field, true, #f_column{type = tuple, val_cli = Val}) ->
    lists:concat([Field, "={", util:to_list(Val), "}"]);
col_to_value(Field, true, #f_column{type = list, val_cli = Val}) ->
    lists:concat([Field, "={", util:to_list(Val), "}"]);
col_to_value(Field, true, F = #f_column{type = custom, add_list_sign = false, val_cli = Val}) ->
    S1 = term_atom_to_str(util:to_list(Val), F),
    lists:concat([Field, "=", S1]);
col_to_value(Field, true, F = #f_column{type = custom, val_cli = Val}) ->
    S1 = term_atom_to_str(lists:concat(["{", util:to_list(Val), "}"]), F),
    lists:concat([Field, "=", S1]);
col_to_value(Field, true, F = #f_column{type = term, add_list_sign = false, val_cli = Val}) ->
    S1 = merge_same_val([term_atom_to_str(util:to_list(Val), F)]),
    lists:concat([Field, "=", S1]);
col_to_value(Field, true, F = #f_column{type = term, val_cli = Val}) ->
    S1 = merge_same_val([term_atom_to_str(lists:concat(["{", util:to_list(Val), "}"]), F)]),
    lists:concat([Field, "=", S1]);
col_to_value(Field, true, #f_column{type = single, val_cli = Val}) ->
    lists:concat([Field, "={", util:to_list(Val), "}"]);
col_to_value(Field, true, #f_column{type = rec, val_cli = Val}) ->
    lists:concat([Field, "=", merge_same_val(["{", util:to_list(Val), "}"])]);
col_to_value(Field, true, #f_column{type = kv, val_cli = Val}) ->
    NewVal = case is_integer(Val) of
                 true ->
                     util:to_list(Val);
                 false ->
                     "\"" ++ util:to_list(Val) ++ "\""
             end,
    lists:concat([Field, "=", NewVal]);
col_to_value(Field, true, #f_column{val_cli = Val}) ->
    lists:concat([Field, "=", util:to_list(Val)]);
col_to_value(_Field, _, #f_column{type = str, add_list_sign = false, val_cli = Val}) ->
    merge_same_val(["[[", util:to_list(Val), "]]"]);
col_to_value(_Field, _, #f_column{type = bstr, add_list_sign = false, val_cli = Val}) ->
    merge_same_val(["[[", util:to_list(Val), "]]"]);
col_to_value(_Field, _, #f_column{type = str, val_cli = Val}) ->
    merge_same_val(["\"", util:to_list(Val), "\""]);
col_to_value(_Field, _, #f_column{type = bstr, val_cli = Val}) ->
    merge_same_val(["\"", util:to_list(Val), "\""]);
col_to_value(_Field, _, #f_column{type = atom, val_cli = Val}) ->
    lists:concat(["\"", util:to_list(Val), "\""]);
col_to_value(_Field, _, #f_column{type = tuple, val_cli = Val}) ->
    lists:concat(["{", util:to_list(Val), "}"]);
col_to_value(_Field, _, F = #f_column{type = custom, add_list_sign = false, val_cli = Val}) ->
    term_atom_to_str(util:to_list(Val), F);
col_to_value(_Field, _, F = #f_column{type = custom, val_cli = Val}) ->
    term_atom_to_str(lists:concat(["{", util:to_list(Val), "}"]), F);
col_to_value(_Field, _, F = #f_column{type = term, add_list_sign = false, val_cli = Val}) ->
    merge_same_val([term_atom_to_str(util:to_list(Val), F)]);
col_to_value(_Field, _, F = #f_column{type = term, val_cli = Val}) ->
    merge_same_val([term_atom_to_str(lists:concat(["{", util:to_list(Val), "}"]), F)]);
col_to_value(_Field, _, #f_column{type = list, val_cli = Val}) ->
    lists:concat(["{", util:to_list(Val), "}"]);
col_to_value(_Field, _, #f_column{type = single, val_cli = Val}) ->
    lists:concat(["{", util:to_list(Val), "}"]);
col_to_value(_Field, _, #f_column{type = rec, val_cli = Val}) ->
    merge_same_val(["{", util:to_list(Val), "}"]);
col_to_value(_Field, _, #f_column{type = kv, val_cli = Val}) ->
    case is_integer(Val) of
        true ->
            util:to_list(Val);
        false ->
            "\"" ++ util:to_list(Val) ++ "\""
    end;
col_to_value(_Field, _, #f_column{val_cli = Val}) ->
    lists:concat([util:to_list(Val)]);
col_to_value(Field, _, _) ->
    ?P(">error 字段[~w]查找不到~n", [Field]),
    exit(1).

term_atom_to_str(S, F) ->
    case util:string_to_term(S) of
        {ok, Term} ->
            do_term_atom_to_str(Term, F);
        _ ->
            S
    end.
do_term_atom_to_str(T, F) when is_tuple(T) ->
    ?S("{~ts}", [string:join([do_term_atom_to_str(I, F) || I <- tuple_to_list(T)], ",")]);
do_term_atom_to_str(A, _F) when is_atom(A) ->
    ?S("'~ts'", [util:to_list(A)]);
do_term_atom_to_str(A, _F) when is_float(A) ->
    ?S("~.2f", [A]);
do_term_atom_to_str(S, #f_column{type_func = TypeF}) when is_list(S) ->
    case TypeF of
        str -> lists:concat(["\"", S, "\""]);
        _ -> lists:concat(["[[", S, "]]"]) 
    end;
do_term_atom_to_str(I, _F) -> util:to_list(I).

%% 获取值
get_val(Field, Row) ->
    case get_col(Field, Row) of
        #f_column{val_cli = Val} when is_list(Val)-> Val;
        #f_column{val_cli = Val} -> Val;
        _ ->
            ?P(">error 字段[~w]查找不到~n", [Field]),
            exit(1)
    end.
%% 获取列
get_col(Field, Row) ->
    lists:keyfind(Field, #f_column.name, Row).

%% 相同值合并处理
merge_same_val(List) ->
    S = lists:concat(List),
    Flag = get(same_check),
    case get(same_val) of 
        M = #{} when Flag =:= true andalso S =/= "{}" -> 
            case is_merge_same_val(S, 0) of
                true -> put(same_val, maps:put(S, maps:get(S, M, 0) + 1, M));
                _ -> pass 
            end;
        _ -> pass 
    end,
    S.
is_merge_same_val([], _) -> false;
is_merge_same_val([${ | _], _) -> true;
is_merge_same_val(_, N) when N > 20 -> true;
is_merge_same_val([I | T], N) when I < 128 -> is_merge_same_val(T, N);
is_merge_same_val([_ | T], N) -> is_merge_same_val(T, N + 1).

%% 构造数组转成map
build_arr_to_map(Cols, all, SpaceStr) ->
    Fileds = [Name || #f_column{name = Name, mod = Mod} <- Cols, (Mod =:= all orelse Mod =:= client)],
    "{\n" ++ do_build_arr_to_map(Fileds, 1, SpaceStr ++ "\t", "") ++ SpaceStr ++ "}\n";
build_arr_to_map(Cols, {mod, Mods}, SpaceStr) ->
    Fileds = [Name || #f_column{name = Name, mod = Mod} <- Cols, lists:member(Mod, Mods)],
    "{\n" ++ do_build_arr_to_map(Fileds, 1, SpaceStr ++ "\t", "") ++ SpaceStr ++ "}\n";
build_arr_to_map(_Cols, Fileds, SpaceStr) ->
    "{\n" ++ do_build_arr_to_map(Fileds, 1, SpaceStr ++ "\t", "") ++ SpaceStr ++ "}".
do_build_arr_to_map([], _N, _SpaceStr, S) ->
    S;
do_build_arr_to_map([Name | T], N, SpaceStr, S) ->
    S1 = SpaceStr ++ util:to_list(Name) ++ " = base[" ++ util:to_list(N) ++ "],\n",
    do_build_arr_to_map(T, N + 1, SpaceStr, S ++ S1).
