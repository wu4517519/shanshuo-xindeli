%%----------------------------------------------------
% 公共工具 xml生成erl格式配置工具回调
%% @author whjing2011@gmail.com
%%----------------------------------------------------
%% 服务端常用回调方法
%% {list, cb_fun, handle, {list, ["DATA"]}} %% 1,2,3
%% {tuple_list, cb_fun, handle, {tuple_list, ["DATA"], [id, name]}} %% {1, <<>>}, {2, <<>>}
%% {record_list, cb_fun, handle, {record_list, ["DATA"], record_name, all}} %% #record_name{id = 1, name = <<>>, type = 1}, #record_name{}
%% {tuple_type, cb_fun, handle, {tuple_type, ["DATA"], type, id}} %% tuple_list(1) -> [1, 2];
%% {record_type, cb_fun, handle, {record_type, ["DATA"], type, record_name, all}} %% record_type(1) -> [#record_name{}];
%% {get_tuple, cb_fun, handle, {get_tuple, ["DATA"], id, [name, type]}} %% get_tuple(1) -> {<<"name", 1};
%% {get_record, cb_fun, handle, {get_record, ["DATA"], id, record_name, all}} %% get_record(1) -> #record_name{};
%% {get_fun, cb_fun, handle, {get_fun, ["DATA"], "get_fun(~s, Type) when Type =:= ~s -> ~s;", [id, type, name]}} %% get_fun(1, Type) when Type =:= 1 -> <<"name">>;
-module(cb_fun).
-export([
        handle/4
        ,row_to_get_string/2
        ,row_to_get_string/4
        ,row_to_record_string/3
        ,row_to_record/3
        ,row_to_string/1
        ,row_to_string/2
        ,kv_to_string/1
        ,all_first_cells/1
        ,row_to_term/2
        ,row_to_term/3
        ,do_tuple_types/3
        ,do_record_types/4
        ,do_row_types/2
        ,get_val/2
]).
-include("common.hrl").
-include("data_config.hrl").

%% 数据生成回调方法 拼成相关替换内容
-spec handle(DataCfg, SheetDatas, Label, Args) -> error | binary() | bitstring() | string() when
    DataCfg :: #data_cfg{},
    SheetDatas :: list(), %% [{SheetName, Cols, [[#f_column{}...]...]}...] ColName:列名 参考cfg.erl中配置的name
    Label :: atom(),
    Args :: tuple().
%% 取指定工作区数据 {_, _, DataL:list()} = lists:keyfind(SheetName, 1, SheetDatas) DataL:[Row = [#f_column{}...],...]
%% 从一行数据中取指定字段值 #f_column{val = Val} = lists:keyfind(ColName, #f_column.name, Row)

%% 取所有工作区所有行第一列为内容输出
%% 结果：1, 2, 3.
handle(_DataCfg, SheetDatas, _Label, list) ->
    handle(_DataCfg, SheetDatas, _Label, {list, all});
%% 取指定工作区所有行第一列为内容输出
handle(_DataCfg, SheetDatas, _Label, {list, Sheets}) ->
    handle(_DataCfg, SheetDatas, _Label, {list, Sheets, ", "});
handle(_DataCfg, SheetDatas, _Label, {list, Sheets, SpiltStr}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    Ids = all_first_cells(NewSheetDatas),
    string:join(Ids, SpiltStr);

%% 取指定工作区所有行指定列为内容输出
%% 结果
%% 一、1, 3, 4
%% 二、{1,2}, {2, 3}
handle(_DataCfg, SheetDatas, _Label, {tuple_list, ValFields}) ->
    handle(_DataCfg, SheetDatas, _Label, {tuple_list, all, ValFields});
handle(_DataCfg, SheetDatas, Label, {tuple_list, Sheets, ValFields}) ->
    handle(_DataCfg, SheetDatas, Label, {tuple_list, Sheets, ValFields, true});
handle(_DataCfg, SheetDatas, _Label, {tuple_list, Sheets, ValFields, true}) ->
    Fun =
    fun(_, Row, L) ->
            [row_to_term(ValFields, Row) | L] %% 取指定列构成元组
    end,
    DataL = gen_data_lib:for_rows(Fun, [], SheetDatas, Sheets),
    string:join(lists:reverse(DataL), ", ");
handle(_DataCfg, SheetDatas, _Label, {tuple_list, Sheets, ValFields, false}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    L = lists:foldl(fun({_SheetName, _Cols, Rows}, L) ->
                tuple_list_not_repeat(Rows, ValFields, L) %% 取指定列构成元组
        end,
        [],
        NewSheetDatas
    ),
    string:join(L, ", ");

%% 取指定工作区所有行指定列为内容输出(record形式)
%% 结果
%% 一、#record{val = 1}, #record{val = 2}
handle(_DataCfg = #data_cfg{record = RecName}, SheetDatas, _Label, {record_list, RecFields}) ->
    handle(_DataCfg, SheetDatas, _Label, {record_list, all, RecName, RecFields});
handle(_DataCfg, SheetDatas, _Label, {record_list, RecName, RecFields}) ->
    handle(_DataCfg, SheetDatas, _Label, {record_list, all, RecName, RecFields});
handle(_DataCfg, SheetDatas, _Label, {record_list, Sheets, RecName, RecFields}) ->
    Fun =
    fun(_, Row, L) ->
            [row_to_record(RecName, RecFields, Row) | L] %% 取指定列构成元组
    end,
    DataL = gen_data_lib:for_rows(Fun, [], SheetDatas, Sheets),
    string:join(lists:reverse(DataL), ", ");

%% 根据KeyFields字段分类形成ValFields元组列表
%% 结果例子
%% 一、list_type(1) -> [1, 2, 3];
%% 二、list_type(1) -> [{1, 2}, {2, 3}];
%% 三、list_type({1, 2}) -> [1, 2, 3];
%% 四、list_typle({1, 2}) -> [{1, 2}, {3, 4}];
handle(_DataCfg, SheetDatas, Label, {tuple_type, KeyFields, ValFields}) ->
    handle(_DataCfg, SheetDatas, Label, {tuple_type, all, KeyFields, ValFields});
handle(_DataCfg, SheetDatas, _Label, {tuple_type, Sheets, KeyFields = [], ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    [{_, DataL}] = do_tuple_types(NewSheetDatas, KeyFields, ValFields),
    string:join(DataL, ", ");
handle(_DataCfg, SheetDatas, Label, {tuple_type, Sheets, KeyFields, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    DataL = do_tuple_types(NewSheetDatas, KeyFields, ValFields),
    %% ?P("===================== ~w", [DataL]),
    DataL1 = [lists:concat([Label, "(", KeyTuple, ") ->   [", string:join(ValTupleL, ", "), "];"]) || {KeyTuple, ValTupleL} <- DataL],
    string:join(DataL1, "\n");
handle(_DataCfg, SheetDatas, Label, {tuple_type, Sheets, KeyFields, NormalFields, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    DataL = do_tuple_types(NewSheetDatas, KeyFields, NormalFields, ValFields),
    %% ?P("===================== ~w", [DataL]),
    DataL1 = [lists:concat([Label, "(", KeyTuple, ") -> {", Normal, ", [", string:join(ValTupleL, ", "), "]};"]) || {KeyTuple, Normal, ValTupleL} <- DataL],
    string:join(DataL1, "\n");

%% 累计式分类
handle(_DataCfg, SheetDatas, Label, {acc_tuple_type, Sheets, KeyField, Max, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    DataL = do_acc_tuple_types(NewSheetDatas, Max, KeyField, ValFields),
    %% ?P("===================== ~w", [DataL]),
    DataL1 = [lists:concat([Label, "(", KeyTuple, ") ->   [", string:join(ValTupleL, ", "), "];"]) || {KeyTuple, ValTupleL} <- DataL],
    string:join(DataL1, "\n");

%% 根据KeyFields字段分类形成RecFields记录列表
%% 结果例子
%% 一、list_record(1) -> [#record{}, #record{}];
%% 四、list_record({1, 2}) -> [#record{}, #record{}];
handle(_DataCfg = #data_cfg{record = RecName}, SheetDatas, Label, {record_type, KeyFields, RecFields}) ->
    handle(_DataCfg, SheetDatas, Label, {record_type, all, KeyFields, RecName, RecFields});
handle(_DataCfg, SheetDatas, Label, {record_type, KeyFields, RecName, RecFields}) ->
    handle(_DataCfg, SheetDatas, Label, {record_type, all, KeyFields, RecName, RecFields});
handle(_DataCfg, SheetDatas, Label, {record_type, Sheets, KeyFields, RecName, RecFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    DataL = do_record_types(NewSheetDatas, KeyFields, RecName, RecFields),
    %% ?P("===================== ~w", [DataL]),
    DataL1 = [lists:concat([Label, "(", KeyTuple, ") ->   [", string:join(RecL, ", "), "];"]) || {KeyTuple, RecL} <- DataL],
    string:join(DataL1, "\n");
handle(_DataCfg, SheetDatas, Label, {record_type, Sheets, KeyFields, NormalFields, RecName, RecFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    DataL = do_record_types(NewSheetDatas, KeyFields, NormalFields, RecName, RecFields),
    %% ?P("===================== ~w", [DataL]),
    DataL1 = [lists:concat([Label, "(", KeyTuple, ") ->   {", NormalTuple, ", [", string:join(RecL, ", "), "]};"]) || {KeyTuple, NormalTuple, RecL} <- DataL],
    string:join(DataL1, "\n");

%% 根据KeyFields字段分类形成ValFields元组列表 并返回指定类型值Val数据
%% 结果例子
%% 一、1, 2, 3;
handle(_DataCfg, SheetDatas, Label, {val_tuple_type, Val, KeyFields, ValFields}) ->
    handle(_DataCfg, SheetDatas, Label, {val_tuple_type, all, Val, KeyFields, ValFields});
handle(_DataCfg, SheetDatas, _Label, {val_tuple_type, Sheets, Val, KeyFields, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    DataL = do_tuple_types(NewSheetDatas, KeyFields, ValFields),
    case lists:keyfind(util:to_list(Val), 1, DataL) of
        {_, ValTupleL} -> string:join(ValTupleL, ", ");
        _ -> ""
    end;

%% 根据KeyFields字段分类形成ValFields元组列表 并返回指定类型值Val数据
%% 结果例子
%% 一、#record{}, #record{};
handle(_DataCfg = #data_cfg{record = RecName}, SheetDatas, Label, {val_record_type, Val, KeyFields, RecFields}) ->
    handle(_DataCfg, SheetDatas, Label, {val_record_type, all, Val, KeyFields, RecName, RecFields});
handle(_DataCfg, SheetDatas, Label, {val_record_type, Val, KeyFields, RecName, RecFields}) ->
    handle(_DataCfg, SheetDatas, Label, {val_record_type, all, Val, KeyFields, RecName, RecFields});
handle(_DataCfg, SheetDatas, _Label, {val_record_type, Sheets, Val, KeyFields, RecName, RecFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    DataL = do_record_types(NewSheetDatas, KeyFields, RecName, RecFields),
    case lists:keyfind(util:to_list(Val), 1, DataL) of
        {_, RecL} -> string:join(RecL, ", ");
        _ -> ""
    end;

%% 所有工作区指定主键返回指定字段#record{}
%% 结果例子
%% 一、get(1) -> #record{key1 = 1, key2 = 2};
%% 二、get({1, 2}) -> #record(key1 = 1, key2 = 2);
handle(DataCfg = #data_cfg{record = RecName}, SheetDatas, Label, {get_record, KeyFields, RecFields}) ->
    handle(DataCfg, SheetDatas, Label, {get_record, all, KeyFields, RecName, RecFields});
handle(DataCfg = #data_cfg{record = RecName}, SheetDatas, Label, {get_record, Sheets, KeyFields, RecFields}) ->
    handle(DataCfg, SheetDatas, Label, {get_record, Sheets, KeyFields, RecName, RecFields});
%% 指定工作区指定主键返回指定字段#record{}
handle(_DataCfg, SheetDatas, Label, {get_record, Sheets, KeyFields, RecName, RecFields}) ->
    clean_primary(),
    Fun =
    fun({SheetName, _}, Row, L) ->
            [row_to_record_string(Label, SheetName, KeyFields, RecName, RecFields, Row) | L]
    end,
    DataL = gen_data_lib:for_rows(Fun, [], SheetDatas, Sheets),
    clean_primary(),
    string:join(DataL, "\n");

%% 行回调 M:F(_DataCfg, SheetDatas, Label, Row)
handle(_DataCfg, SheetDatas, Label, {row_data, Sheets, KeyFields, M, F}) ->
    Fun =
    fun(_, Row, L) ->
            Record = M:F(_DataCfg, SheetDatas, Label, Row),
            R = case KeyFields of
                false -> Record;
                _ ->
                    KeyTuple = row_to_term(KeyFields, Row),
                    lists:concat([Label, "(", KeyTuple, ") -> \n", Record, ";"])
            end,
            [R | L]
    end,
    DataL = gen_data_lib:for_rows(Fun, [], SheetDatas, Sheets),
    string:join(DataL, "\n");

%% 每行数据使用指定函数处理
handle(_DataCfg, SheetDatas, _Label, {row_fun, Sheets, Fun}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    L = lists:foldl(fun({_SheetName, _Cols, Rows}, L) ->
                L1 = lists:filtermap(Fun, Rows),
                L ++ L1
        end,
        [],
        NewSheetDatas
    ),
    string:join(L, "\n");

%% 所有工作区指定字段Field返回指定term()
%% 结果例子
%% 一、get(1) -> 1;
%% 二、get(1) -> {1, 2, 3};
%% 三、get({1, 2}) -> 3;
%% 四、get({1, 2}) -> {3, 4, 5}
%% 五、get({1, 2}) -> {3, {4, 5}}
%% 六、get({1, 2}) -> [{key1, 1}, {key2, 2}]
%% 七、get({1, 2}) -> [3, 4, 5]
handle(DataCfg, SheetDatas, Label, {get_tuple, KeyFields, ValFields}) ->
    handle(DataCfg, SheetDatas, Label, {get_tuple, all, KeyFields, ValFields});
%% 指定工作区指定字段Filed返回指定tuple()
handle(DataCfg, SheetDatas, Label, {get_tuple, Sheets, KeyFields, ValFields}) ->
    handle(DataCfg, SheetDatas, Label, {get_term, Sheets, tuple, KeyFields, ValFields});
handle(DataCfg, SheetDatas, Label, {get_list, Sheets, KeyFields, ValFields}) ->
    handle(DataCfg, SheetDatas, Label, {get_term, Sheets, list, KeyFields, ValFields});
handle(DataCfg, SheetDatas, Label, {get_key_tuple, Sheets, KeyFields, ValFields}) ->
    handle(DataCfg, SheetDatas, Label, {get_term, Sheets, key_tuple, KeyFields, ValFields});
handle(DataCfg, SheetDatas, Label, {get_define_tuple, Sheets, KeyFields, ValFields}) ->
    handle(DataCfg, SheetDatas, Label, {get_term, Sheets, define_tuple, KeyFields, ValFields});
handle(_DataCfg, SheetDatas, Label, {get_term, Sheets, TermType, KeyFields, ValFields}) ->
    NewSheetDatas = gen_data_lib:filter_sheet(SheetDatas, Sheets),
    clean_primary(),
    Data = lists:foldl(fun({SheetName, _Cols, Rows}, L) ->
                L1 = rows_to_term(SheetName, Rows, Label, TermType, KeyFields, ValFields, []),
                L ++ L1
        end,
        [],
        NewSheetDatas
    ),
    clean_primary(),
    string:join(Data, "\n");

%% 用指定字段值潜换方法内容 所有行独立
%% 特殊方法构造使用
%% {get_luck_rand, cb_fun, handle, {get_fun, ["技能幸运概率"], "get_luck_rand(~s, LuckVal) when LuckVal >= ~s andalso LuckVal =< ~s -> [~s,~s,~s,~s,~s];", [id, min_luck, max_luck, rand1, rand2, rand3, rand4, rand5]}}
%% {get, cb_fun, handle, {get_fun, ["数据"], "get(~s) -> ~s;", [id, val]}}
%% {get_record, cb_fun, handle, {get_fun, ["数据"], "get_record(~s) -> #record_name{id = ~s, name = ~s};", [id, id, name]}}
handle(_DataCfg, SheetDatas, _Label, {get_fun, Sheets, FunStr, ArgFields}) ->
    handle(_DataCfg, SheetDatas, _Label, {get_fun, Sheets, FunStr, ArgFields, "\n"});
handle(_DataCfg, SheetDatas, _Label, {get_fun, Sheets, FunStr, ArgFields, JoinStr}) ->
    Fun =
    fun(_, Row, L) ->
            Fun1 =
            fun({rec, RecName, RecFields}) ->
                    row_to_record(RecName, RecFields, Row);
               (Field) ->
                    util:to_list(get_val(Field, Row))
            end,
            ArgVals = lists:map(Fun1, ArgFields),
            [io_lib:format(FunStr, ArgVals) | L]
    end,
    DataL = gen_data_lib:for_rows(Fun, [], SheetDatas, Sheets),
    string:join(DataL, JoinStr);

%% 用指定字段值潜换方法内容 所有行形成列表
%% 特殊方法构造使用
%% {list_tuple, cb_fun, handle, {list_fun, ["技能幸运概率"], "{~s,~s,~s,~s,~s}", [rand1, rand2, rand3, rand4, rand5]}}
%% {list_val, cb_fun, handle, {list_fun, ["数据"], "~s", [val]}}
%% {list_record, cb_fun, handle, {list_fun, ["数据"], "#record_name{id = ~s, name = ~s}", [id, name]}}
handle(_DataCfg, SheetDatas, _Label, {list_fun, Sheets, FunStr, ArgFields}) ->
    Fun =
    fun(_, Row, L) ->
            ArgVals = [util:to_list(get_val(Field, Row)) || Field <- ArgFields],
            [io_lib:format(FunStr, ArgVals) | L]
    end,
    DataL = gen_data_lib:for_rows(Fun, [], SheetDatas, Sheets),
    string:join(DataL, ",");

%% 取指定列最大值
handle(_DataCfg, SheetDatas, _Label, {get_max, Sheets, Field}) ->
    AllRows = lists:concat([Rows || {SheetName, _Cols, Rows} <- SheetDatas, (Sheets =:= all orelse lists:member(SheetName, Sheets))]),
    MaxVal = lists:max([0 | [util:to_integer(get_val(Field, Row)) || Row <- AllRows]]),
    util:to_list(MaxVal);

%% 取指定列最小值
handle(_DataCfg, SheetDatas, _Label, {get_min, Sheets, Field}) ->
    AllRows = lists:concat([Rows || {SheetName, _Cols, Rows} <- SheetDatas, (Sheets =:= all orelse lists:member(SheetName, Sheets))]),
    MinVal = lists:min([0 | [util:to_integer(get_val(Field, Row)) || Row <- AllRows]]),
    util:to_list(MinVal);

%% 取指定列数值和
handle(_DataCfg, SheetDatas, _Label, {get_sum, Sheets, Field}) ->
    AllRows = lists:concat([Rows || {SheetName, _Cols, Rows} <- SheetDatas, (Sheets =:= all orelse lists:member(SheetName, Sheets))]),
    SumVal = lists:sum([util:to_integer(get_val(Field, Row)) || Row <- AllRows]),
    util:to_list(SumVal);

%% 获取kv
handle(_DataCfg, _SheetDatas, Label, {kv, KVType}) ->
    List = gen_data_lib:kv(KVType),
    DataL = [?S("~w(~w) -> ?T(\"~ts\");", [Label, V, unicode:characters_to_binary(K)]) || {K,V} <- List],
    string:join(DataL, "\n");

handle(_DataCfg, _SheetDatas, _Label, _Args) -> %% 配置不到
    ?P("匹配不到相关处理方法：~w", [_Args]),
    error.

%%-----------------------------------------------------
%% 内部方法
%%-----------------------------------------------------

%% 获取值
get_val({val, Val}, _Row) ->
    Val;
get_val(Idx, Row) when is_integer(Idx) andalso Idx > 0 andalso Idx =< length(Row) ->
    #f_column{val = Val} = lists:nth(Idx, Row),
    Val;
get_val(Field, Row) ->
    case gen_data_lib:get_col(Field, Row) of
        #f_column{val = Val} when is_list(Val)->
            Val;
        #f_column{val = Val} ->
            Val;
        _ ->
            ?P(error, ">error 字段[~w]查找不到~n", [Field]),
            throw("get_val_error"),
            exit(1)
    end.

%% 把一行数据转换成Label(Id) -> Val;
row_to_get_string(Label, _Row = [#f_column{val = Id}, #f_column{val = Val} | _]) ->
    lists:concat([Label, "(", Id, ") -> ", Val , ";"]).

%% 把一行数据转换成Label(Id) -> Val;
row_to_get_string(Label, Row, Field1, Field2) ->
    Id = get_val(Field1, Row),
    Val = get_val(Field2, Row),
    lists:concat([Label, "(", Id, ") -> ", Val , ";"]).

%% 把一行数据转换成 Label(Field) -> {KeyFields};
rows_to_term(_SheetName, [], _Label, _TermType, _KeyFields, _ValFields, L) ->
    lists:reverse(L);
rows_to_term(SheetName, [Row | T], Label, TermType, KeyFields, ValFields, L) ->
    KeyTuple = row_to_term(KeyFields, Row),
    case row_to_term(TermType, ValFields, Row) of
        _ when KeyTuple =:= "val_not_exist" -> rows_to_term(SheetName, T, Label, TermType, KeyFields, ValFields, L);
        "val_not_exist" -> rows_to_term(SheetName, T, Label, TermType, KeyFields, ValFields, L);
        ValTuple ->
            case primary_key(SheetName, Label, KeyTuple) of 
                true -> 
                    rows_to_term(SheetName, T, Label, TermType, KeyFields, ValFields, L);
                _ ->
                    S = lists:concat([Label, "(", KeyTuple, ") -> ", ValTuple, ";"]),
                    rows_to_term(SheetName, T, Label, TermType, KeyFields, ValFields, [S | L])
            end
    end.

%% 把一行数据转换成 {Fields} | [Fields]
row_to_term([val_not_exist | Fields], Row) ->
    row_to_term(val_not_exist, Fields, Row);
row_to_term([val_not_exist_tuple | Fields], Row) ->
    row_to_term(val_not_exist_tuple, Fields, Row);
row_to_term(Fields, Row) ->
    row_to_term(tuple, Fields, Row).
row_to_term(TermType, Fields, Row) ->
    util:to_list(do_row_to_term(TermType, Fields, Row)).
do_row_to_term(_TermType, {rec, RecName, RecFields}, Row) ->
    row_to_record(RecName, RecFields, Row);
do_row_to_term(_TermType, {term_key, Name, N}, Row) ->
    case lists:keyfind(Name, #f_column.name, Row) of
        #f_column{val = Val} ->
            case util:string_to_term(Val) of
                {ok, ValT} when is_tuple(ValT) -> element(N, ValT);
                _ -> null
            end;
        _ -> null
    end;
do_row_to_term(TermType, all_nonull, Row) ->
    Fields = [Name || #f_column{name = Name, mod = Mod, val = Val} <- Row, (Mod =:= all orelse Mod =:= server), Val =/= val_not_exist],
    do_row_to_term(TermType, Fields, Row);
do_row_to_term(TermType, all, Row) ->
    Fields = [Name || #f_column{name = Name, mod = Mod} <- Row, (Mod =:= all orelse Mod =:= server)],
    do_row_to_term(TermType, Fields, Row);
do_row_to_term(TermType, {mod, NeedMod}, Row) when is_atom(NeedMod) ->
    Fields = [Name || #f_column{name = Name, mod = Mod} <- Row, (Mod =:= NeedMod)],
    do_row_to_term(TermType, Fields, Row);
do_row_to_term(TermType = tuple, Fields, Row) when is_list(Fields) ->
    NewRow = [do_row_to_term(TermType, Field, Row) || Field <- Fields],
    list_to_tuple(NewRow);
do_row_to_term(TermType = val_not_exist_tuple, Fields, Row) when is_list(Fields) ->
    NewRow = [do_row_to_term(TermType, Field, Row) || Field <- Fields],
    NRow = [R || R <- NewRow, R =/= val_not_exist],
    list_to_tuple(NRow);
do_row_to_term(TermType = val_not_exist_to_list, Fields, Row) when is_list(Fields) ->
    NewRow = [do_row_to_term(TermType, Field, Row) || Field <- Fields],
    Fun = fun(val_not_exist) -> "[]";
        (R) -> R
    end,
    NRow = [Fun(R) || R <- NewRow],
    list_to_tuple(NRow);
do_row_to_term(TermType = val_not_exist, Fields, Row) when is_list(Fields) ->
    NewRow = [do_row_to_term(TermType, Field, Row) || Field <- Fields],
    NRow = [R || R <- NewRow, R =/= val_not_exist],
    lists:concat(["[", string:join(NRow, ", "), "]"]);
do_row_to_term(TermType, Fields, Row) when is_list(Fields) ->
    NewRow = [do_row_to_term(TermType, Field, Row) || Field <- Fields],
    lists:concat(["[", string:join(NewRow, ", "), "]"]);
do_row_to_term(key_tuple, Field, Row) ->
    lists:concat(["{", Field, ", ", get_val(Field, Row), "}"]);
do_row_to_term(define_tuple, Field, Row) ->
    lists:concat(["{?", Field, ", ", get_val(Field, Row), "}"]);
do_row_to_term(_TermType, Field, Row) ->
    get_val(Field, Row).

%% 把一行数据构成 #RecName{RecFields};
row_to_record(RecName, Fields, Row) ->
    row_to_record(RecName, Fields, Row, true).
row_to_record(RecName, all, Row, Flag) ->
    RecFields = [Name || #f_column{name = Name, mod = Mod} <- Row, (Mod =:= all orelse Mod =:= server)],
    row_to_record(RecName, RecFields, Row, Flag);
row_to_record(RecName, all_nonull, Row, Flag) ->
    RecFields = [Name || #f_column{name = Name, mod = Mod, val = Val} <- Row, (Mod =:= all orelse Mod =:= server), Val =/= val_not_exist],
    row_to_record(RecName, RecFields, Row, Flag);
row_to_record(RecName, NeedMod, Row, Flag) when is_atom(NeedMod) ->
    RecFields = [Name || #f_column{name = Name, mod = Mod} <- Row, Mod =:= NeedMod],
    row_to_record(RecName, RecFields, Row, Flag);
row_to_record(new_map, RecFields, Row, Flag = true) ->
    lists:concat(["\t#{\n\t\t", row_to_string(Row, RecFields, Flag, false), "\n\t}"]);
row_to_record(RecName, RecFields, Row, Flag = true) ->
    lists:concat(["\t#", RecName, "{\n\t\t", row_to_string(Row, RecFields, Flag), "\n\t}"]);
row_to_record(new_map, RecFields, Row, Flag) ->
    lists:concat(["#{", row_to_string(Row, RecFields, Flag, false), "}"]);
row_to_record(RecName, RecFields, Row, Flag) ->
    lists:concat(["#", RecName, "{", row_to_string(Row, RecFields, Flag), "}"]).

%% 把一行数据构成相关Label(KeyFields) -> #RecName{RecFields};
row_to_record_string(Label, SheetName, KeyFields, RecName, RecFields, Row) ->
    KeyTuple = row_to_term(KeyFields, Row),
    Record = row_to_record(RecName, RecFields, Row),
    primary_key(SheetName, Label, KeyTuple),
    lists:concat([Label, "(", KeyTuple, ") -> \n", Record, ";"]).

%% 清除主键缓存
clean_primary() ->
    [erase(Key) || {Key = {primary_key, _}, _} <- get()].

%% 主键检查
primary_key(SheetName, Label, Val) ->
    case put({primary_key, Val}, 1) of
        undefined -> false;
        _ -> ?P(">警告 工作区[~ts][~w]要求为主键的数据内容出现重复值[~ts]~n", [SheetName, Label, util:to_list(Val)]), true
    end.

%% 把一行数据转换成Label(Id) -> record{};
row_to_record_string(Label, new_map, Row = [#f_column{val = Id} | _]) ->
    lists:concat([Label, "(", Id, ") ->\n    #{\n      ", row_to_string(Row, false), "\n  };"]);
row_to_record_string(Label, Rec, Row = [#f_column{val = Id} | _]) ->
    lists:concat([Label, "(", Id, ") ->\n    #", Rec, "{\n      ", row_to_string(Row), "\n  };"]).

%% 一行数据转换处理 [{K1, V1}, {K2, V2}...] ========> "K1 = V1, K2 = V2, ..."
row_to_string(Row) ->
    row_to_string(Row, all, true).
row_to_string(Row, Fields) ->
    row_to_string(Row, Fields, true, true).
row_to_string(Row, Fields, Flag) ->
    row_to_string(Row, Fields, Flag, true).
row_to_string(Row, all, Flag, IsRec) ->
    Fields = [Name || #f_column{name = Name, mod = Mod} <- Row, (Mod =:= all orelse Mod =:= server)],
    row_to_string(Row, Fields, Flag, IsRec);
row_to_string(Row, all_nonull, Flag, IsRec) ->
    Fields = [Name || #f_column{name = Name, mod = Mod, val = Val} <- Row, (Mod =:= all orelse Mod =:= server), Val =/= val_not_exist],
    row_to_string(Row, Fields, Flag, IsRec);
row_to_string(Row, NeedMod, Flag, IsRec) when is_atom(NeedMod) ->
    Fields = [Name || #f_column{name = Name, mod = Mod} <- Row, (Mod =:= NeedMod)],
    row_to_string(Row, Fields, Flag, IsRec);
row_to_string(Row, Fields, Flag, IsRec) ->
    L = lists:foldl(fun(SubFields = [_ | _], L1) ->
                [kv_to_string({get_field_name(SubFields), row_to_term(SubFields, Row)}, IsRec) | L1];
            ({rec, Name, RecName, SubFields}, L1) ->
                [kv_to_string({Name, row_to_record(RecName, SubFields, Row, false)}, IsRec) | L1];
            (all, L1) ->
                L2 = [kv_to_string({Name, Val}, IsRec) || #f_column{name = Name, mod = Mod, val = Val} <- Row, (Mod =:= all orelse Mod =:= server), Val =/= val_not_exist],
                lists:reverse(L2) ++ L1;
            ({Field, Fun}, L1) when is_function(Fun) ->
                case Fun(Field, Row) of
                    {ok, S} -> [kv_to_string({Field, S}, IsRec) | L1];
                    _ -> L1
                end;
            (Field, L1) ->
                case gen_data_lib:get_col(Field, Row) of
                    F = #f_column{val = Val} when Val =/= val_not_exist -> [kv_to_string(F, IsRec) | L1];
                    _ -> L1
                end
        end,
        [],
        Fields
    ),
    case Flag of
        true -> string:join(lists:reverse(L), "\n\t\t,");
        _ -> string:join(lists:reverse(L), ", ")
    end.

%% 从数组获取首字段名
get_field_name([Fields | _]) ->
    get_field_name(Fields);
get_field_name(Field) ->
    Field.

%% 一个字段转换处理 {K, V} ==========> "K = V"
kv_to_string(Data) ->
    kv_to_string(Data, true).
kv_to_string(#f_column{name = K, rec_name = undefined, val = V}, IsRec) ->
    kv_to_string({K, V}, IsRec);
kv_to_string(#f_column{rec_name = K, val = V}, IsRec) ->
    kv_to_string({K, V}, IsRec);
kv_to_string({K, V}, true) ->
    lists:concat([K, " = ", util:to_list(V)]);
kv_to_string({K, V}, false) ->
    lists:concat([K, " => ", util:to_list(V)]).


%% 获取所有行数据中第一字段列表
all_first_cells(SheetDatas) ->
    Fun =
    fun(_, [#f_column{val = Id} | _], L) ->
            [util:to_list(Id) | L]
    end,
    gen_data_lib:for_rows(Fun, [], SheetDatas).

%% 根据指定字段[KeyTuple]划分类型取字段[ValTuple]
do_tuple_types(SheetDatas, KeyFields, ValFields) ->
    Fun =
    fun(_, Row, L1) ->
            KeyTuple = row_to_term(KeyFields, Row), %% 取指定字段值
            ValTuple = row_to_term(ValFields, Row), %% 取指定字段值
            case lists:keyfind(KeyTuple, 1, L1) of
                {_, L2} ->
                    L2_1 = lists:delete(ValTuple, L2), %% 确定值不重复
                    lists:keyreplace(KeyTuple, 1, L1, {KeyTuple, [ValTuple | L2_1]});
                _ -> [{KeyTuple, [ValTuple]} | L1]
            end
    end,
    DataL = gen_data_lib:for_rows(Fun, [], SheetDatas),
    lists:reverse([{Type, lists:reverse(L)} || {Type, L} <- DataL]).
do_tuple_types(SheetDatas, KeyFields, NormalFields, ValFields) ->
    Fun =
    fun(_, Row, L1) ->
            KeyTuple = row_to_term(KeyFields, Row), %% 取指定字段值
            ValTuple = row_to_term(ValFields, Row), %% 取指定字段值
            NormalTuple = row_to_term(NormalFields, Row), %% 取指定字段值
            case lists:keyfind(KeyTuple, 1, L1) of
                {_, _, L2} ->
                    L2_1 = lists:delete(ValTuple, L2), %% 确定值不重复
                    lists:keyreplace(KeyTuple, 1, L1, {KeyTuple, NormalTuple, [ValTuple | L2_1]});
                _ -> [{KeyTuple, NormalTuple, [ValTuple]} | L1]
            end
    end,
    DataL = gen_data_lib:for_rows(Fun, [], SheetDatas),
    lists:reverse([{Type, NormalTuple, lists:reverse(L)} || {Type, NormalTuple, L} <- DataL]).

%% 根据指定字段[KeyTuple]划分类型取字段[ValTuple]
do_acc_tuple_types(SheetDatas, Max, KeyField, ValFields) ->
    Fun =
    fun(_, Row, L1) ->
            KeyVal = util:to_integer(get_val(KeyField, Row)),
            ValTuple = row_to_term(ValFields, Row), %% 取指定字段值
            Fun1 = fun(KeyTuple, L1_1) ->
                          case lists:keyfind(KeyTuple, 1, L1_1) of
                              {_, L2} ->
                                  L2_1 = lists:delete(ValTuple, L2), %% 确定值不重复
                                  lists:keyreplace(KeyTuple, 1, L1_1, {KeyTuple, [ValTuple | L2_1]});
                              _ -> [{KeyTuple, [ValTuple]} | L1_1]
                          end
                  end,
            lists:foldl(Fun1, L1, lists:seq(KeyVal, Max))
    end,
    DataL = gen_data_lib:for_rows(Fun, [], SheetDatas),
    lists:reverse([{Type, lists:reverse(L)} || {Type, L} <- DataL]).

%% 根据指定字段[KeyTuple]划分类型取记录[record{}]
do_record_types(SheetDatas, KeyFields, RecName, RecFields) ->
    Fun =
    fun(_, Row, L1) ->
            KeyTuple = row_to_term(KeyFields, Row), %% 取指定字段值
            Rec = row_to_record(RecName, RecFields, Row), %% 取指定字段值
            case lists:keyfind(KeyTuple, 1, L1) of
                {_, L2} ->
                    L2_1 = lists:delete(Rec, L2), %% 确定值不重复
                    lists:keyreplace(KeyTuple, 1, L1, {KeyTuple, [Rec | L2_1]});
                _ -> [{KeyTuple, [Rec]} | L1]
            end
    end,
    DataL = gen_data_lib:for_rows(Fun, [], SheetDatas),
    lists:reverse([{Type, lists:reverse(L)} || {Type, L} <- DataL]).

%% 根据指定字段[KeyTuple]划分类型取记录[record{}]
do_record_types(SheetDatas, KeyFields, NormalFields, RecName, RecFields) ->
    Fun =
    fun(_, Row, L1) ->
            KeyTuple = row_to_term(KeyFields, Row), %% 取指定字段值
            Rec = row_to_record(RecName, RecFields, Row), %% 取指定字段值
            NormalTuple = row_to_term(NormalFields, Row), %% 取指定字段值
            case lists:keyfind(KeyTuple, 1, L1) of
                {_, _, L2} ->
                    L2_1 = lists:delete(Rec, L2), %% 确定值不重复
                    lists:keyreplace(KeyTuple, 1, L1, {KeyTuple, NormalTuple, [Rec | L2_1]});
                _ -> [{KeyTuple, NormalTuple, [Rec]} | L1]
            end
    end,
    DataL = gen_data_lib:for_rows(Fun, [], SheetDatas),
    lists:reverse([{Type, NormalTuple, lists:reverse(L)} || {Type, NormalTuple, L} <- DataL]).

%% 根据指定字段[KeyTuple]划分类型取记录[#f_column{}]
do_row_types(SheetDatas, KeyFields) ->
    Fun =
    fun(_, Row, L1) ->
            KeyTuple = row_to_term(KeyFields, Row), %% 取指定字段值
            case lists:keyfind(KeyTuple, 1, L1) of
                {_, L2} ->
                    lists:keyreplace(KeyTuple, 1, L1, {KeyTuple, [Row | L2]});
                _ -> [{KeyTuple, [Row]} | L1]
            end
    end,
    DataL = gen_data_lib:for_rows(Fun, [], SheetDatas),
    lists:reverse([{Type, lists:reverse(L)} || {Type, L} <- DataL]).

%% 不重复tuple列表
tuple_list_not_repeat([], _ValFields, L) ->
    lists:reverse(L);
tuple_list_not_repeat([Row | T], ValFields, L) ->
    Val = row_to_term(ValFields, Row),
    case lists:member(Val, L) of
        true -> tuple_list_not_repeat(T, ValFields, L);
        _ -> tuple_list_not_repeat(T, ValFields, [Val | L])
    end.
