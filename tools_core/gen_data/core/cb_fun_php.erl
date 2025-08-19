%%----------------------------------------------------
% 工具公共库 xml生成php格式工具回调
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(cb_fun_php).
-export([handle/3, rows_to_array/4, row_to_array/2]).
-include("common.hrl").
-include("data_config.hrl").

%% 数据生成回调方法 拼成相关替换内容
-spec handle(DataCfg, SheetDatas, Args) -> error | binary() | bitstring() | string() when
    DataCfg :: #data_cfg{},
    SheetDatas :: list(), %% [{SheetName, Cols, [[#f_column{}...]...]}...] ColName:列名 参考cfg.erl中配置的name
    Args :: tuple().
%% 取指定工作区数据 {_, _, DataL:list()} = lists:keyfind(SheetName, 1, SheetDatas) DataL:[Row = [#f_column{}...],...]
%% 从一行数据中取指定字段值 #f_column{val = Val} = lists:keyfind(ColName, #f_column.name, Row)

%% 取所有工作区所有字段数据
handle(_DataCfg, SheetDatas, do_all) ->
    handle(_DataCfg, SheetDatas, {fields, all});

%% 获取所有工作区指定字段数据
handle(_DataCfg, SheetDatas, {fields, Sheets}) ->
    handle(_DataCfg, SheetDatas, {fields, Sheets, all});

%% 获取指定工作区指定字段数据
handle(_DataCfg, SheetDatas, {fields, Sheets, Fields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(fun({_SheetName, _Cols, Rows}, L) ->
                %% ?P("============================~w", [length(Rows)]),
                L1 = rows_to_array(Rows, 0, Fields, []),
                L ++ L1
        end,
        [],
        NewSheetDatas
    ),
    lists:concat(["<?php \n\t return array(\n\t\t", string:join(lists:reverse(Data), ",\n\t\t"), "\n\t);"]);

%% 获取指定工作区指定字段数据
handle(_DataCfg, SheetDatas, {array, Sheets, Key, Fields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(fun({_SheetName, _Cols, Rows}, L) ->
                %% ?P("============================~w", [length(Rows)]),
                L1 = rows_to_array(Rows, Key, Fields, []),
                L ++ L1
        end,
        [],
        NewSheetDatas
    ),
    lists:concat(["<?php \n\t return array(\n\t\t", string:join(lists:reverse(Data), ",\n\t\t"), "\n\t);"]);

%% 获取指定工作区指定字段数据
handle(_DataCfg, SheetDatas, {format, Sheets, Str, Fields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(fun({_SheetName, _Cols, Rows}, L) ->
                %% ?P("============================~w", [length(Rows)]),
                L1 = rows_to_str(Rows, Str, Fields, []),
                L ++ L1
        end,
        [],
        NewSheetDatas
    ),
    lists:concat(["<?php \n return array(\n\t", string:join(lists:reverse(Data), ",\n\t"), "\n);"]);

%% 获取指定工作区指定字段数据
handle(_DataCfg, SheetDatas, {txt, Sheets, Fields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(fun({_SheetName, _Cols, Rows}, L) ->
                %% ?P("============================~w", [length(Rows)]),
                L1 = rows_to_txt(Rows, Fields, []),
                L ++ L1
        end,
        [],
        NewSheetDatas
    ),
    string:join(lists:reverse(Data), "\n");

%% 获取指定工作区指定字段数据
handle(_DataCfg, SheetDatas, {str, Str, Sheets, Fields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Data = lists:foldl(fun({_SheetName, _Cols, Rows}, L) ->
                %% ?P("============================~w", [length(Rows)]),
                L1 = rows_to_str(Rows, Str, Fields, []),
                L ++ L1
        end,
        [],
        NewSheetDatas
    ),
    string:join(lists:reverse(Data), "\n");

%% KV配置生成PHP配置 
handle(kv, KvL = [_ | _], File) ->
    L = [lists:concat(["'", Key, "'=>\"", Val, "\""]) || {Val, Key} <- KvL],
    S = unicode:characters_to_binary(lists:concat(["<?php \n\t return array(\n\t\t", string:join(L, ", \n\t\t"), "\n\t);"])),
    case file:write_file(File, S) of
        ok -> ?P("> 已生成文件: ~s~n", [File]);
        Err1 -> ?P("> 生成文件[~s]时发生异常: ~w~n", [File, Err1])
    end;

handle(_DataCfg, _SheetDatas, _Args) -> %% 配置不到
    ?P("匹配不到相关处理方法：~w", [_Args]),
    error.

%%----------------------------------------
%% 内部方法
%%----------------------------------------

%% 多行数据转文本
rows_to_txt([], _Fields, L) ->
    L;
rows_to_txt(Rows = [Row | _], all, L) ->
    Fields = [Name || #f_column{name = Name, mod = Mod} <- Row, (Mod =:= all orelse Mod =:= php orelse Mod =:= kv_php)],
    rows_to_txt(Rows, Fields, L);
rows_to_txt([Row | T], Fields, L) ->
    L1 = [lists:keyfind(Field, #f_column.name, Row) || Field <- Fields],
    NewArrStr = string:join([util:to_list(Val) || #f_column{cell_val = Val} <- L1], ","),
    rows_to_txt(T, Fields, [NewArrStr |  L]).

%% 多行数据转文本
rows_to_str([], _Str, _Fields, L) ->
    L;
rows_to_str(Rows = [Row | _], Str, all, L) ->
    Fields = [Name || #f_column{name = Name, mod = Mod} <- Row, (Mod =:= all orelse Mod =:= php orelse Mod =:= kv_php)],
    rows_to_str(Rows, Str, Fields, L);
rows_to_str([Row | T], Str, Fields, L) ->
    Fun = fun(Field = pre_quest) ->
            #f_column{val = Val} = lists:keyfind(Field, #f_column.name, Row),
            case catch util:string_to_term(Val) of
                {ok, [Id | _]} -> util:to_list(Id);
                {ok, Id} when is_integer(Id) -> util:to_list(Id);
                _ -> "0"
            end;
        ({kv, Field}) ->
            #f_column{val = Val} = lists:keyfind(Field, #f_column.name, Row),
            util:to_list(Val);
        (Field) ->
            #f_column{cell_val = Val} = lists:keyfind(Field, #f_column.name, Row),
            util:to_list(Val)
    end,
    L1 = lists:map(Fun, Fields),
    NewArrStr = ?S(Str, L1),
    rows_to_str(T, Str, Fields, [NewArrStr |  L]).

%% 多行数据转PHP数组
rows_to_array([], _Key, _Fields, L) ->
    L;
rows_to_array(Rows = [Row | _], Key, all, L) ->
    Fields = [Name || #f_column{name = Name, mod = Mod} <- Row, (Mod =:= all orelse Mod =:= php orelse Mod =:= kv_php)],
    rows_to_array(Rows, Key, Fields, L);
rows_to_array([Row | T], Key, Fields, L) ->
    NewRow = [F || F = #f_column{name = Name} <- Row, lists:member(Name, Fields)],
    %% ?P("======================== ~w", [length(NewRow)]),
    NewArrStr = row_to_array(NewRow, []),
    case Key of 
        0 -> rows_to_array(T, Key, Fields, [NewArrStr |  L]);
        _ -> 
            #f_column{val = Val} = lists:keyfind(Key, #f_column.name, Row),
            rows_to_array(T, Key, Fields, [?S("'~s'=>~s", [util:to_list(Val), NewArrStr]) |  L])
    end.

%% 行数据转二进制
row_to_array([], L) ->
    lists:concat(["array(", string:join(lists:reverse(L), ", "), ")"]);
row_to_array([F = #f_column{name = N, val = Val} | T], L) when is_integer(Val) ->
    V = util:to_list(Val),
    S = lists:concat(["'", N, "'=>\"", V, "\""]),
    row_to_array(T, add_kv_name(F, [S | L]));
row_to_array([F = #f_column{name = N, cell_val = Val} | T], L) ->
    V = util:to_list(Val),
    S = lists:concat(["'", N, "'=>\"", util:replace(V, "\"", "\\\""), "\""]),
    row_to_array(T, add_kv_name(F, [S | L]));
row_to_array([{Key, Val} | T], L) ->
    V = util:to_list(Val),
    S = lists:concat(["'", Key, "'=>\"", V, "\""]),
    row_to_array(T, [S | L]).

%% 增加KV名称　
add_kv_name(#f_column{type = kv, kv_type = KVType, mod = kv_php, name = Name, val = Val1, cell_val = Val2}, L) when is_integer(Val1) ->
    Val = case is_integer(Val1) of 
        true -> Val1;
        _ -> Val2 
    end,
    case lists:keyfind(Val, 2, gen_data_lib:kv(KVType)) of 
        {Key, _} -> 
            S = lists:concat(["'", Name, "_name'=>\"", Key, "\""]),
            [S | L];
        {Key, _, _} ->
            S = lists:concat(["'", Name, "_name'=>\"", Key, "\""]),
            [S | L];
        _ -> L
    end;
add_kv_name(_F, L) ->
    L.
