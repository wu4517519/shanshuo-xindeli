%%----------------------------------------------------
% 生成js配置回调
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(cb_fun_json).
-export([handle/4 ,to_js_module/1, col_to_value/3, get_val/2]).

-include("common.hrl").
-include("data_config.hrl").
%%----------------------------------------
%% {get, cb_fun_json, handle, {key_val, ["DATA"], [id], all}}
%% {get, cb_fun_json, handle, {val_str, ["DATA"], [id], all}}
%% {list, cb_fun_json, handle, {list_val, ["DATA"], [id]}}
%% {list, cb_fun_json, handle, {type_val, ["DATA"], [type], [id]}}
%% {list, cb_fun_json, handle, {type_get_val, ["DATA"], [type,id], [val]}}
%% {get, cb_fun_json, handle, {format, ["DATA"], "~s={~s}", [id,code]}}
%% {get, cb_fun_json, handle, {format, ["DATA"], fun(Row)-> "id=1" end}}
%% {get, cb_fun_json, handle, {type_get_max, Sheets, KeyFields, Field}}
%% {get, cb_fun_json, handle, {type_get_last_row, Sheets, KeyFields, ValFields}}
%% {get, cb_fun_json, handle, {get_max, Sheets, Field}}

%% 获取指定工作区指定字段数据
handle(#data_cfg{}, SheetDatas, Label, {val, Sheets, KeyFields, ValFields}) ->
    NewSheetDatas = [{_, Cols, _} | _] = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                rows_to_term(lists:reverse(Rows), Label, KeyFields, ValFields, false, false, L)
        end,
        [],
        NewSheetDatas
    ),
    NewData = string:join(lists:reverse(Data), ",\n"),
    D1 = lists:concat(["\"data_", Label, "_length\" : ", length(Data), ",\n"]),
    D2 = lists:concat(["\"data_", Label, "_fields\" : [", build_fields(Cols, ValFields), "],\n"]),
    D3 = lists:concat(["\"data_", Label, "\" : {\n", NewData, "\n}"]),
    lists:concat([D1, D2, D3]);

%% 获取指定工作区指定字段数据
handle(#data_cfg{}, SheetDatas, Label, {key_val, Sheets, KeyFields, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                rows_to_term(lists:reverse(Rows), Label, KeyFields, ValFields, false, true, L)
        end,
        [],
        NewSheetDatas
    ),
    NewData = string:join(Data, ",\n"),
    D1 = lists:concat(["\"data_", Label, "_length\" : ", length(Data), ",\n"]),
    D2 = lists:concat(["\"data_", Label, "\" : {\n", NewData, "\n}"]),
    lists:concat([D1, D2]);

%% 获取指定工作区指定字段数据
handle(#data_cfg{}, SheetDatas, Label, {format, Sheets, Fun}) ->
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
    D1 = lists:concat(["\"data_", Label, "_length\" : ", length(Data), ",\n"]),
    D2 = lists:concat(["\"data_", Label, "\" : {\n", NewData, "\n}"]),
    lists:concat([D1, D2]);

%% 获取指定工作区指定字段数据
handle(DataCfg, SheetDatas, Label, {format, Sheets, Str, ValFields}) ->
    handle(DataCfg, SheetDatas, Label, {format, Sheets, Str, ValFields, false});
handle(#data_cfg{}, SheetDatas, Label, {format, Sheets, Str, ValFields, Flag}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                format_rows(Rows, Str, ValFields, Flag, L)
        end,
        [],
        NewSheetDatas
    ),
    NewData = string:join(lists:reverse(Data), ",\n"),
    D1 = lists:concat(["\"data_", Label, "_length\" : ", length(Data), ",\n"]),
    D2 = lists:concat(["\"data_", Label, "\" : {\n", NewData, "\n}"]),
    lists:concat([D1, D2]);

handle(DataCfg, SheetDatas, Label, {list_val, Sheets, ValFields}) ->
    handle(DataCfg, SheetDatas, Label, {list_val, Sheets, ValFields, true});
handle(DataCfg, SheetDatas, Label, {list_val, Sheets, ValFields, IsKV}) when is_boolean(IsKV) ->
    handle(DataCfg, SheetDatas, Label, {list_val, Sheets, ValFields, IsKV, true});
handle(#data_cfg{}, SheetDatas, Label, {list_val, Sheets, ValFields, IsKV, Repeat}) when is_boolean(IsKV) andalso is_boolean(Repeat) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                list_rows_to_term(Rows, Label, [], ValFields, IsKV, Repeat, L)
        end,
        [],
        NewSheetDatas
    ),
    NewData = string:join(lists:reverse(Data), ",\n"),
    D1 = lists:concat(["\"data_", Label, "_length\" : ", length(Data), ",\n"]),
    D2 = lists:concat(["\"data_", Label, "\" : [\n", NewData, "\n]"]),
    lists:concat([D1, D2]);

handle(DataCfg, SheetDatas, Label, {list_val, Sheets, KeyFields, ValFields}) ->
    handle(DataCfg, SheetDatas, Label, {list_val, Sheets, KeyFields, ValFields, true});
handle(DataCfg, SheetDatas, Label, {list_val, Sheets, KeyFields, ValFields, IsKV}) ->
    handle(DataCfg, SheetDatas, Label, {list_val, Sheets, KeyFields, ValFields, IsKV, true});
handle(#data_cfg{}, SheetDatas, Label, {list_val, Sheets, KeyFields, ValFields, IsKV, Repeat}) ->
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
    D1 = lists:concat(["\"data_", Label, "_length\" : ", length(Data), ",\n"]),
    D2 = lists:concat(["\"data_", Label, "\" : {\n", NewData, "\n}"]),
    lists:concat([D1, D2]);

handle(DataCfg, SheetDatas, Label, {type_val, Sheets, KeyFields, ValFields}) ->
    handle(DataCfg, SheetDatas, Label, {type_val, Sheets, KeyFields, [], ValFields});
handle(#data_cfg{}, SheetDatas, Label, {type_val, Sheets, KeyFields, NormalFields, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    L1 = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                rows_split_type(lists:reverse(Rows), KeyFields ++ NormalFields, L)
        end,
        [],
        NewSheetDatas
    ),
    Data = rows_split_type_to_lua(L1, KeyFields, NormalFields, ValFields, true, "", ""),
    D1 = lists:concat(["\"data_", Label, "_length\" : ", length(L1), ",\n"]),
    D2 = lists:concat(["\"data_", Label, "\" : ", Data, ""]),
    lists:concat([D1, D2]);

handle(#data_cfg{}, SheetDatas, Label, {type_get_val, Sheets, KeyFields, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    L1 = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                rows_split_type(lists:reverse(Rows), KeyFields, L)
        end,
        [],
        NewSheetDatas
    ),
    Data = rows_split_type_to_lua2(L1, KeyFields, ValFields, true, "\t", ""),
    D1 = lists:concat(["\"data_", Label, "_length\" : ", length(L1), ",\n"]),
    D2 = lists:concat(["\"data_", Label, "\" : ", Data, ""]),
    lists:concat([D1, D2]);

handle(#data_cfg{}, SheetDatas, Label, {type_get_max, Sheets, KeyFields, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    L1 = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                rows_split_type(Rows, KeyFields, L)
        end,
        [],
        NewSheetDatas
    ),
    Data = rows_split_type_to_lua2(L1, KeyFields, ValFields, max, "\t", ""),
    D1 = lists:concat(["\"data_", Label, "_length\" : ", length(L1), ",\n"]),
    D2 = lists:concat(["\"data_", Label, "\" : ", Data, ""]),
    lists:concat([D1, D2]);

handle(#data_cfg{}, SheetDatas, Label, {type_get_last_row, Sheets, KeyFields, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    L1 = lists:foldl(
        fun({_SheetName, _Cols, Rows}, L) ->
                rows_split_type(Rows, KeyFields, L)
        end,
        [],
        NewSheetDatas
    ),
    Data = rows_split_type_to_lua2(L1, KeyFields, ValFields, last_row, "\t", ""),
    D1 = lists:concat(["\"data_", Label, "_length\" : ", length(L1), ",\n"]),
    D2 = lists:concat(["\"data_", Label, "\" : ", Data, ""]),
    lists:concat([D1, D2]);

%% 获取kv
handle(#data_cfg{}, _SheetDatas, Label, {kv, KVType}) ->
    List = gen_data_lib:kv(KVType),
    Data = [?S("\t\"~w\":\"~ts\"", [V, unicode:characters_to_binary(K)]) || {K,V} <- List],
    lists:concat(["\"data_", Label, "\" : {\n", string:join(Data, ",\n"), "\n}"]);

%% 取指定列最大值
handle(#data_cfg{}, SheetDatas, Label, {get_max, Sheets, Field}) ->
    AllRows = lists:concat([Rows || {SheetName, _Cols, Rows} <- SheetDatas, (Sheets =:= all orelse lists:member(SheetName, Sheets))]),
    MaxVal = lists:max([0 | [util:to_integer(get_val(Field, Row)) || Row <- AllRows]]),
    Max = util:to_list(MaxVal),
    lists:concat(["\"data_", Label, "_max\" : ", Max, ",\n"]);

handle(_DataCfg, _SheetDatas, _Label, _Args) -> %% 配置不到
    ?P("匹配不到相关处理方法：~w~n", [_Args]),
    error.

%% 转换成变量名
to_js_module(LuaName) ->
    DataList = string:tokens(atom_to_list(LuaName), "_"),
    to_js_module(DataList, []).
to_js_module([], DataList) -> list_to_atom(lists:concat(lists:reverse(DataList)));
to_js_module([Data | T], DataList) ->
    [H | Data1] = Data,
    NewH = string:to_upper(H),
    NewData = [NewH | Data1],
    to_js_module(T, [NewData | DataList]).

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
        ValTuple ->
            S = case KeyTuple of
                [] ->
                    lists:concat(["\t", ValTuple]);
                _ when IsFun =:= str ->
                    lists:concat(["\t\"", to_key(KeyTuple), "\":\"", ValTuple, "\""]);
                _ ->
                    lists:concat(["\t\"", to_key(KeyTuple), "\":", ValTuple])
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
            S = lists:concat(["\t\"", KeyTuple, "\": ", "[", string:join(ValTuple, ", "), "]"]),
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
rows_split_type_to_lua([], _KeyFields, _NormalFields, _ValFields, _IsKV, SpaceStr, S) ->
    "{" ++ S ++ SpaceStr ++ "}";
rows_split_type_to_lua([{Val, L1} | T], KeyFields = [_], NormalFields, ValFields, IsKV, SpaceStr, S) ->
    RowStrL = case NormalFields of 
        [] -> [row_to_value(ValFields, IsKV, Row) || Row <- L1];
        _ -> rows_split_type_to_lua_(L1, NormalFields, ValFields, IsKV, [])
    end,
    RowStr = string:join(RowStrL, "," ++ SpaceStr),
    S1 = SpaceStr ++ "\"" ++ to_key(Val) ++ "\":[" ++ RowStr ++ "" ++ SpaceStr ++ "]" ++ is_end(T) ++ "\n",
    rows_split_type_to_lua(T, KeyFields, NormalFields, ValFields, IsKV, SpaceStr, S ++ S1);
rows_split_type_to_lua([{Val, L1} | T], KeyFields = [_ | KeyT], NormalFields, ValFields, IsKV, SpaceStr, S) ->
    S1 = SpaceStr ++ "\"" ++ to_key(Val) ++ "\":" ++ rows_split_type_to_lua(L1, KeyT, NormalFields, ValFields, IsKV, SpaceStr ++ "", "") ++ is_end(T) ++ "\n",
    rows_split_type_to_lua(T, KeyFields, NormalFields, ValFields, IsKV, SpaceStr, S ++ S1).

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
    S1 = SpaceStr ++ "\"" ++ to_key(Val) ++ "\": " ++ util:to_list(MaxVal)   ++ is_end(T) ++ "\n",
    rows_split_type_to_lua2(T, KeyFields, ValField, IsKV, SpaceStr, S ++ S1);
rows_split_type_to_lua2([{Val, L1} | T], KeyFields = [_], ValFields, IsKV = last_row, SpaceStr, S) ->
    [Row | _] = L1,
    S1 = SpaceStr ++ "\"" ++ to_key(Val) ++ "\": " ++ row_to_value(ValFields, true, Row) ++ is_end(T) ++ "\n",
    rows_split_type_to_lua2(T, KeyFields, ValFields, IsKV, SpaceStr, S ++ S1);
rows_split_type_to_lua2([{Val, L1} | T], KeyFields = [_], ValFields, IsKV, SpaceStr, S) ->
    RowStrL = [row_to_value(ValFields, IsKV, Row) || Row <- L1],
    RowStr = string:join(RowStrL, ",\n\t" ++ SpaceStr),
    S1 = SpaceStr ++ "\"" ++ to_key(Val) ++ "\": " ++ RowStr ++ is_end(T) ++ "\n",
    rows_split_type_to_lua2(T, KeyFields, ValFields, IsKV, SpaceStr, S ++ S1);
rows_split_type_to_lua2([{Val, L1} | T], KeyFields = [_ | KeyT], ValFields, IsKV, SpaceStr, S) ->
    S1 = SpaceStr ++ "\"" ++ to_key(Val) ++ "\": " ++ rows_split_type_to_lua2(L1, KeyT, ValFields, IsKV, SpaceStr ++ "\t", "") ++ is_end(T) ++ "\n",
    rows_split_type_to_lua2(T, KeyFields, ValFields, IsKV, SpaceStr, S ++ S1).

is_end([]) -> "";
is_end(_) -> ",".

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

to_key(V = [$" | _]) -> string:strip(V, both, $");
to_key(V = [$' | _]) -> string:strip(V, both, $');
to_key(V) -> util:to_list(V).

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
    case IsKV of 
        true -> lists:concat(["{", string:join(NewRow, ","), "}"]);
        _ -> lists:concat(["[", string:join(NewRow, ","), "]"]) 
    end;
row_to_value({mod, Mods}, IsKV, Row) ->
    Fields = [Name || #f_column{name = Name, mod = Mod} <- Row, lists:member(Mod, Mods)],
    NewRow = [do_row_to_value(Field, IsKV, Row) || Field <- Fields],
    case IsKV of 
        true -> lists:concat(["{", string:join(NewRow, ","), "}"]);
        _ -> lists:concat(["[", string:join(NewRow, ","), "]"]) 
    end;
row_to_value(Fields, IsKV, Row) when is_list(Fields) ->
    NewRow = [do_row_to_value(Field, IsKV, Row) || Field <- Fields],
    case IsKV of 
        true -> lists:concat(["{", string:join(NewRow, ","), "}"]);
        _ -> lists:concat(["[", string:join(NewRow, ","), "]"])
    end;
row_to_value(Field, _IsKV, Row) ->
    do_row_to_value(Field, false, Row).

do_row_to_value(Field, IsKV, Row) ->
    F = get_col(Field, Row),
    col_to_value(Field, IsKV, F).
col_to_value({Field,_}, IsKV, F) ->
    col_to_value(Field, IsKV, F);
col_to_value(Field, true, #f_column{type = str, add_list_sign = false, val_cli = Val}) ->
    lists:concat(["\"", Field, "\":", merge_same_val(["\"", util:to_list(Val), "\""])]);
col_to_value(Field, true, #f_column{type = bstr, add_list_sign = false, val_cli = Val}) ->
    lists:concat(["\"", Field, "\":", merge_same_val(["\"", to_list(Val), "\""])]);
col_to_value(Field, true, #f_column{type = str, val_cli = Val}) ->
    lists:concat(["\"", Field, "\":", merge_same_val(["\"", util:to_list(Val), "\""])]);
col_to_value(Field, true, #f_column{type = bstr, val_cli = Val}) ->
    lists:concat(["\"", Field, "\":", merge_same_val(["\"", to_list(Val), "\""])]);
col_to_value(Field, true, #f_column{type = atom, val_cli = Val}) ->
    lists:concat(["\"", Field, "\":\"", util:to_list(Val), "\""]);
col_to_value(Field, true, F = #f_column{type = tuple, val_cli = Val}) ->
    lists:concat(["\"", Field, "\":[", replace_fields(F, Val), "]"]);
col_to_value(Field, true, F = #f_column{type = list, val_cli = Val}) ->
    lists:concat(["\"", Field, "\":[", replace_fields(F, Val), "]"]);
col_to_value(Field, true, #f_column{type = custom, add_list_sign = false, val_cli = Val}) ->
    S1 = term_atom_to_str(util:to_list(Val)),
    lists:concat(["\"", Field, "\":", S1]);
col_to_value(Field, true, #f_column{type = custom, val_cli = Val}) ->
    S1 = term_atom_to_str(lists:concat(["{", util:to_list(Val), "}"])),
    lists:concat(["\"", Field, "\":", S1]);
col_to_value(Field, true, #f_column{type = term, add_list_sign = false, val_cli = Val}) ->
    S1 = merge_same_val([term_atom_to_str(util:to_list(Val))]),
    lists:concat(["\"", Field, "\":", S1]);
col_to_value(Field, true, #f_column{type = term, val_cli = Val}) ->
    S1 = merge_same_val([term_atom_to_str(lists:concat(["{", util:to_list(Val), "}"]))]),
    lists:concat(["\"", Field, "\":", S1]);
col_to_value(Field, true, #f_column{type = single, val_cli = Val}) ->
    lists:concat(["\"", Field, "\":[", util:to_list(Val), "]"]);
col_to_value(Field, true, F = #f_column{type = rec, val_cli = Val}) ->
    lists:concat(["\"", Field, "\":", merge_same_val(["[", replace_fields(F, Val), "]"])]);
col_to_value(Field, true, #f_column{type = kv, val_cli = Val}) ->
    NewVal = case is_integer(Val) of
                 true ->
                     util:to_list(Val);
                 false ->
                     "\"" ++ util:to_list(Val) ++ "\""
             end,
    lists:concat(["\"", Field, "\":", NewVal]);
col_to_value(Field, true, #f_column{val_cli = Val}) ->
    lists:concat(["\"", Field, "\":", util:to_list(Val)]);
col_to_value(_Field, _, #f_column{type = str, add_list_sign = false, val_cli = Val}) ->
    merge_same_val(["\"", util:to_list(Val), "\""]);
col_to_value(_Field, _, #f_column{type = bstr, add_list_sign = false, val_cli = Val}) ->
    merge_same_val(["\"", util:to_list(Val), "\""]);
col_to_value(_Field, _, #f_column{type = str, val_cli = Val}) ->
    merge_same_val(["\"", util:to_list(Val), "\""]);
col_to_value(_Field, _, #f_column{type = bstr, val_cli = Val}) ->
    merge_same_val(["\"", util:to_list(Val), "\""]);
col_to_value(_Field, _, #f_column{type = atom, val_cli = Val}) ->
    lists:concat(["\"", util:to_list(Val), "\""]);
col_to_value(_Field, _, F = #f_column{type = tuple, val_cli = Val}) ->
    lists:concat(["[", replace_fields(F, Val), "]"]);
col_to_value(_Field, _, #f_column{type = custom, add_list_sign = false, val_cli = Val}) ->
    term_atom_to_str(util:to_list(Val));
col_to_value(_Field, _, #f_column{type = custom, val_cli = Val}) ->
    term_atom_to_str(lists:concat(["{", util:to_list(Val), "}"]));
col_to_value(_Field, _, #f_column{type = term, add_list_sign = false, val_cli = Val}) ->
    merge_same_val([term_atom_to_str(util:to_list(Val))]);
col_to_value(_Field, _, #f_column{type = term, val_cli = Val}) ->
    merge_same_val([term_atom_to_str(lists:concat(["{", util:to_list(Val), "}"]))]);
col_to_value(_Field, _, F = #f_column{type = list, val_cli = Val}) ->
    lists:concat(["[", replace_fields(F, Val), "]"]);
col_to_value(_Field, _, #f_column{type = single, val_cli = Val}) ->
    lists:concat(["[", util:to_list(Val), "]"]);
col_to_value(_Field, _, F = #f_column{type = rec, val_cli = Val}) ->
    merge_same_val(["[", replace_fields(F, Val), "]"]);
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

term_atom_to_str(S) ->
    case util:string_to_term(S) of
        {ok, Term} ->
            do_term_atom_to_str(Term);
        _ ->
            S
    end.
do_term_atom_to_str(T) when is_tuple(T) ->
    ?S("[~ts]", [string:join([do_term_atom_to_str(I) || I <- tuple_to_list(T)], ",")]);
do_term_atom_to_str(A) when is_atom(A) ->
    ?S("\"~ts\"", [util:to_list(A)]);
do_term_atom_to_str(A) when is_float(A) ->
    ?S("~.2f", [A]);
do_term_atom_to_str(S) when is_list(S) ->
    lists:concat(["\"", S, "\""]);
do_term_atom_to_str(I) -> util:to_list(I).

%% 构造数组转成map
build_fields(Cols, all) ->
    Fileds = [?S("\"~w\"", [Name]) || #f_column{name = Name, mod = Mod} <- Cols, (Mod =:= all orelse Mod =:= client)],
    string:join(Fileds, ",");
build_fields(Cols, {mod, Mods}) ->
    Fileds = [?S("\"~w\"", [Name]) || #f_column{name = Name, mod = Mod} <- Cols, lists:member(Mod, Mods)],
    string:join(Fileds, ",");
build_fields(_Cols, Fileds) ->
    string:join([?S("\"~w\"", [Name]) || Name <- Fileds], ",").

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
get_col({Field, Fun}, Row) ->
    Fun(get_col(Field, Row));
get_col(Field, Row) ->
    lists:keyfind(Field, #f_column.name, Row).

%% 相同值合并处理
merge_same_val(List) ->
    S = lists:concat(List),
    S.

to_list(Str) ->
    S = util:to_list(Str),
    util:replace(S, "\n", "\\n").

replace_fields(#f_column{fields = Fields = [_ | _]}, S) ->
    do_replace_fields(Fields, util:to_list(S));
replace_fields(_, S) ->
    util:to_list(S).
do_replace_fields([], S) ->
    case re:run(S, "({[^{}:]*?})", [unicode, {capture, [1], list}, global, ungreedy]) of
        {match, MatchList} ->
            S1 = lists:foldl(fun([I], S1) -> 
                I1 = util:replace(I, "{", "["),
                I2 = util:replace(I1, "}", "]"),
                util:replace(S1, I, I2)
            end, S, MatchList),
            do_replace_fields([], S1);
        nomatch ->
            S;
        {error, _Err} ->
            S
    end;
do_replace_fields([#f_column{type = term, name = Name, mod = Mod} | T], S) when Mod =:= all orelse Mod =:= client ->
    S1 = util:replace(S, ?S("~w =", [Name]), ?S("\"~w\":", [Name])),
    S2 = util:replace(S1, ?S("~w=", [Name]), ?S("\"~w\":", [Name])),
    S3 = util:replace(S2, "'", "\""),
    do_replace_fields(T, S3);
do_replace_fields([#f_column{name = Name, mod = Mod} | T], S) when Mod =:= all orelse Mod =:= client ->
    S1 = util:replace(S, ?S("~w =", [Name]), ?S("\"~w\":", [Name])),
    S2 = util:replace(S1, ?S("~w=", [Name]), ?S("\"~w\":", [Name])),
    do_replace_fields(T, S2);
do_replace_fields([_ | T], S) ->
    do_replace_fields(T, S).
