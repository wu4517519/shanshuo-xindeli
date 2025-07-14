%%----------------------------------------------------
%% 数据库访问接口封装
%%
%% 使用的数据库驱动是emysql，这里的对一些常用的数据库
%% 操作进行重新封装，忽略了一些不常使用到的返回信息
%% 以方便使用，如果你需要这些返回信息，可以直接使用emysql
%% 的接口，目前这里提供的接口都不支持同时处理多条查询或更新，比如:
%% "select * from role where name = 'yeahoo'; update role set login = 1"
%%
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(db).
-export(
    [
        init/0
        ,execute/1
        ,execute/2
        ,execute/3
        ,insert/1
        ,insert/2
        ,insert/3
        ,select_limit/3
        ,select_limit/4
        ,get_one/1
        ,get_one/2
        ,get_one/3
        ,get_row/1
        ,get_row/2
        ,get_row/3
        ,get_all/1
        ,get_all/2
        ,get_all/3
        ,get_all4page/4
        ,format_sql/2
        ,replace/2
        ,update/3
        ,insert_vals_sql/1
        ,batch_insert/3
        ,batch_replace/3
        ,get_insert_sql/3
        ,get_replace_sql/3
        ,c/0
        ,t/1
        ,prepare/2
    ]
).
-include("common.hrl").
-include("emysql.hrl").
-include("role.hrl").

-define(NEW_SRV_LARGE_CONN_TIME, 86400).  %% 开新服后维持大连接的时间（单位：秒）

%% @doc 数据库连接初始化
-spec init() -> ok.
init() ->
    [DbHost, DbPort, DbUser, DbPass, DbName, DbEncode, DbConnNumMin, DbConnNumMax] = sys_env:get(db_cfg),
    emysql:add_pool(?DB, DbConnNumMin, DbConnNumMax, DbUser, DbPass, DbHost, DbPort, DbName, DbEncode).

%% @doc 执行一条数据库语句，注意：不能用这个接口执行查询类的语句
-spec execute(bitstring() | string()) -> {ok,non_neg_integer()} | {error, any()}.
execute(Sql) ->
    execute(Sql, []).

%% @doc 执行一条数据库语句，带参数，注意：不能用这个接口执行查询类的语句
-spec execute(bitstring() | string(), [any()]) -> {ok,non_neg_integer()} | {error, any()}.
execute(Sql, Args) ->
    execute(Sql, Args, emysql_app:default_timeout()).

%% @doc 执行一条数据库语句，带参数，注意：不能用这个接口执行查询类的语句
-spec execute(bitstring() | string(), [any()], integer()) -> {ok, non_neg_integer()} | {error, any()}.
execute(Sql, Args, Timeout) ->
    case catch emysql:execute(?DB, Sql, Args, Timeout) of
        #ok_packet{affected_rows = Rows} -> {ok, Rows};
        Err -> format_error(Sql, Args, Err)
    end.

%% @doc 执行SQL插入 返回insertId
-spec insert(bitstring() | string()) -> {ok, non_neg_integer()} | {error, any()}.
insert(Sql) ->
    insert(Sql, []).

%% @doc 执行SQL插入 返回insertId
-spec insert(bitstring() | string(), list()) -> {ok, non_neg_integer()} | {error, any()}.
insert(Sql, Args) ->
    insert(Sql, Args, emysql_app:default_timeout()).

%% @doc 执行一条数据库语句，带参数，注意：不能用这个接口执行查询类的语句
-spec insert(bitstring() | string(), [any()], integer()) -> {ok, non_neg_integer()} | {error, any()}.
insert(Sql, Args, Timeout) ->
    case catch emysql:execute(?DB, Sql, Args, Timeout) of
        #ok_packet{insert_id = Id} -> {ok, Id};
        Err -> format_error(Sql, Args, Err)
    end.

%% @doc 执行分页查询，返回结果中的所有行
-spec select_limit(bitstring() | string(), non_neg_integer(), pos_integer()) ->
    {ok, [any()]} | {error, any()}.
select_limit(Sql, Offset, Num) ->
    select_limit(Sql, [], Offset, Num).

%% @doc 执行分页查询(带格式化参数)，返回结果中的所有行
-spec select_limit(bitstring() | string(), [any()], non_neg_integer(), pos_integer()) ->
    {ok, [any()]} | {error, any()}.
select_limit(Sql, Args, Offset, Num) ->
    S = list_to_binary([Sql, " limit ", integer_to_list(Offset), ", ", integer_to_list(Num)]),
    case catch emysql:execute(?DB, S, Args) of
        #result_packet{rows = Rows} -> {ok, Rows};
        Err -> format_error(Sql, Args, Err)
    end.

%% @doc 取出查询结果中的第一行第一列(不带格式化参数)
%% <div>注意：必须确保返回结果中不会多于一行一列，其它情况或未找到时返回{error, undefined}</div>
-spec get_one(bitstring() | string()) -> {ok, any()} | {error, any()}.
get_one(Sql) ->
    get_one(Sql, []).

%% @doc 取出查询结果中的第一行第一列(带有格式化参数)
%% <div>注意：必须确保返回结果中不会多于一行一列，其它情况或未找到时返回{error, undefined}</div>
-spec get_one(bitstring() | string(), [any()]) -> {ok, any()} | {error, any()}.
get_one(Sql, Args) ->
    get_one(Sql, Args, emysql_app:default_timeout()).

%% @doc 取出查询结果中的第一行第一列(带有格式化参数)
%% <div>注意：必须确保返回结果中不会多于一行一列，其它情况或未找到时返回{error, undefined}</div>
-spec get_one(bitstring() | string(), [any()], integer()) -> {ok, any()} | {error, any()}.
get_one(Sql, Args, Timeout) ->
    case catch emysql:execute(?DB, Sql, Args, Timeout) of
        #result_packet{rows = [[R]]} -> {ok, R};
        #result_packet{rows = []} -> {error, undefined};
        Err -> format_error(Sql, Args, Err)
    end.

%% @doc 取出查询结果中的第一行
%% <div>注意：必须确保返回结果中不会多于一行，其它情况或未找到时返回{ok, undefined}</div>
-spec get_row(bitstring() | string()) -> {ok, [any()]} | {error, any()}.
get_row(Sql) ->
    get_row(Sql, []).

%% @doc 取出查询结果中的第一行(带有格式化参数)
%% <div>注意：必须确保返回结果中不会多于一行，其它情况或未找到时返回{ok, undefined}</div>
-spec get_row(bitstring() | string(), [any()]) -> {ok, [any()]} | {error, any()}.
get_row(Sql, Args) ->
    get_row(Sql, Args, emysql_app:default_timeout()).

%% @doc 取出查询结果中的第一行(带有格式化参数)
%% <div>注意：必须确保返回结果中不会多于一行，其它情况或未找到时返回{ok, undefined}</div>
-spec get_row(bitstring() | string(), [any()], integer()) -> {ok, [any()]} | {error, any()}.
get_row(Sql, Args, Timeout) ->
    case catch emysql:execute(?DB, Sql, Args, Timeout) of
        #result_packet{rows = [R]} -> {ok, R};
        #result_packet{rows = []} -> {error, undefined};
        Err -> format_error(Sql, Args, Err)
    end.

%% @doc 取出查询结果中的所有行
-spec get_all(bitstring() | string()) -> {ok, any()} | {error, any()}.
get_all(Sql) ->
    get_all(Sql, []).

%% @doc 取出查询结果中的所有行
-spec get_all(bitstring() | string(), [any()]) -> {ok, any()} | {error, any()}.
get_all(Sql, Args) ->
    get_all(Sql, Args, emysql_app:default_timeout()).

%% @doc 取出查询结果中的所有行
-spec get_all(bitstring() | string(), [any()], integer()) -> {ok, any()} | {error, any()}.
get_all(Sql, Args, Timeout) ->
    case catch emysql:execute(?DB, Sql, Args, Timeout) of
        #result_packet{rows = R} -> {ok, R};
        Err -> format_error(Sql, Args, Err)
    end.

%% @doc 翻页读取数据
-spec get_all4page(bitstring(), list(), pos_integer(), pos_integer()) -> {ok, list()} | {error, any()}.
get_all4page(Sql, Args, Timeout, PageSize) ->
    NewSql =  list_to_binary([Sql, <<" limit ?, ?">>]),
    do_get_all4page(NewSql, Args, Timeout, 0, PageSize, []).
do_get_all4page(NewSql, Args, Timeout, PageIndex, PageSize, AllData) ->
    case get_all(NewSql, Args ++ [PageIndex * PageSize, PageSize], Timeout) of
        {ok, []} -> {ok, AllData};
        {ok, Rs} ->
            do_get_all4page(NewSql, Args, Timeout, PageIndex + 1, PageSize, Rs ++ AllData);
        {error, Reason} ->
            {error, Reason}
    end.

%% @doc 格式化SQL语句
-spec format_sql(Sql::bitstring(), Args::list()) -> bitstring().
format_sql(Sql, Args) ->
    NewArgs = [emysql_util:encode(A) || A <- Args],
    unicode:characters_to_binary(io_lib:format(Sql, NewArgs)).

%% @spec batch_insert(Table, Keys, Data) -> {ok, Id} | {error, bitstring()}
%% Table = atom()
%% Keys = [atom()]
%% Data = [[any()]]
%% Id = int()
%% @doc  批量insert操作（返回第一条的id
batch_insert(_Table, _Keys, []) -> 0;
batch_insert(Table, Keys, Data = [_ | _]) when length(Data) > 10000 ->
    {L1, L2} = lists:split(10000, Data),
    batch_insert(Table, Keys, L1),
    batch_insert(Table, Keys, L2);
batch_insert(Table, Keys, Data) ->
    insert(get_insert_sql(Table, Keys, Data)).

%% @spec batch_replace(Table, Keys, Data) -> {ok, Affected} | {error, bitstring()}
%% Table = atom()
%% Keys = [atom()]
%% Data = [[any()]]
%% Affected = integer()
%% @doc  批量replace操作（返回影响行数
batch_replace(_Table, _Keys, []) -> 0;
batch_replace(Table, Keys, Data = [_ | _]) when length(Data) > 10000 ->
    {L1, L2} = lists:split(10000, Data),
    batch_replace(Table, Keys, L1),
    batch_replace(Table, Keys, L2);
batch_replace(Table, Keys, Data) ->
    execute(get_replace_sql(Table, Keys, Data)).


%% @spec replace(Table, KVList) -> {ok, Affected} | {error, bitstring()}
%% Table = atom()
%% KVList = [{Key, Val}]
%% Key = atom()
%% Val = any()
%% Affected = integer()
%% @doc  replace操作（返回影响行数
replace(Table, KVList) ->
    <<_:1/binary, KeysBin/binary>> = list_to_binary([[",`", atom_to_list(Key), "`"]||{Key, _Val} <- KVList]),
    Args = [Val || {_key, Val} <- KVList],
    VALSBin = list_to_binary(["(?", lists:duplicate(length(KVList)-1, ",?") ,");"]),
    Sql = list_to_binary(["REPLACE INTO `", atom_to_list(Table), "`(",KeysBin, ") VALUES", VALSBin]),
    execute(Sql, Args).


%% @spec replace(Table, SetKVList, KeyKVList) -> {ok, Affected} | {error, bitstring()}
%% Table = atom()
%% SetKVList = [{Key, Val}]
%% KeyKVList = [{Key, Val}]
%% Key = atom()
%% Val = any()
%% Affected = integer()
%% @doc  replace操作（返回影响行数
update(Table, SetKVList, KeyKVList) ->
    <<_:1/binary, SetsBin/binary>> = list_to_binary([[",`", atom_to_list(Key), "`=?"]||{Key, _Val} <- SetKVList]),
    Args = [Val || {_key, Val} <- SetKVList],
    Sql = list_to_binary(["UPDATE `", atom_to_list(Table), "` SET ",SetsBin]),
    case KeyKVList of
    [] -> execute(<<Sql/binary, ";">>, Args);
    _ ->
        <<_:4/binary, KeysBin/binary>> = list_to_binary([[" AND `", atom_to_list(Key), "`=?"]||{Key, _Val} <- KeyKVList]),
        Sql2 = <<Sql/binary, " WHERE ", KeysBin/binary>>,
        Args2 = Args ++ [Val || {_key, Val} <- KeyKVList],
        execute(<<Sql2/binary, ";">>, Args2)
    end.

%% @spec get_insert_sql(Table, Keys, Data) -> Sql
%% Table = atom()
%% Keys = [atom()]
%% Data = [[any()]]
%% Sql = binary()
%% @doc 生成insert sql，可以直接用 @see execute/1操作
get_insert_sql(Table, Keys, Data) ->
    <<_:1/binary, KeysBin/binary>> = list_to_binary([[",`", atom_to_list(Key),"`"]|| Key <- Keys]),
    SqlHead = list_to_binary(["INSERT INTO `", atom_to_list(Table), "`(",KeysBin, ") VALUES"]),
    SqlBody = get_insert_sql_f1(Data, []),
    <<SqlHead/binary, SqlBody/binary>>.
%% 多行合并
get_insert_sql_f1([], Res) -> list_to_binary(lists:reverse(Res));
get_insert_sql_f1([Row], Res) ->
    SqlBody = list_to_binary(["(~ts", lists:duplicate(length(Row)-1, ",~ts") ,");"]),
    get_insert_sql_f1([], [format_sql(SqlBody, Row)|Res]);
get_insert_sql_f1([Row|T], Res) ->
    SqlBody = list_to_binary(["(~ts", lists:duplicate(length(Row)-1, ",~ts") ,"),"]),
    get_insert_sql_f1(T, [format_sql(SqlBody, Row)|Res]).

%% @spec get_replace_sql(Table, Keys, Data) -> Sql
%% Table = atom()
%% Keys = [atom()]
%% Data = [[any()]]
%% Sql = binary()
%% @doc 生成replace sql，可以直接用 @see execute/1操作
get_replace_sql(Table, Keys, Data) ->
    <<_:1/binary, KeysBin/binary>> = list_to_binary([[",`", atom_to_list(Key),"`"]|| Key <- Keys]),
    SqlHead = list_to_binary(["REPLACE INTO `", atom_to_list(Table), "`(",KeysBin, ") VALUES"]),
    SqlBody = get_insert_sql_f1(Data, []),
    <<SqlHead/binary, SqlBody/binary>>.

%%
prepare(StmtName, Statement) ->
    emysql:prepare(StmtName, Statement).


%% @doc 创建插入语句值部分
-spec insert_vals_sql(Fields::list()) -> bitstring().
insert_vals_sql(Fields) ->
    Sql = lists:concat(["(", string:join(lists:duplicate(length(Fields), "~ts"), ","), ")"]),
    format_sql(Sql, Fields).

%% 错误信息处理
format_error(Sql, _Args, Err = #error_packet{msg = Msg}) -> 
    ?ERR("[Database Error]: Sql=~s Error:~w", [Sql, Err]),
    {error, Msg};
format_error(Sql, _Args, Err) ->
    ?ERR("[Database Error]: Sql=~s Error:~w", [Sql, Err]),
    {error, Err}.


%% ----------------------------------------------------
%% 内部方法
%% ----------------------------------------------------
%% 根据开服时间获取数据库连接池最低连接数
%%get_min_conn_num(DbConnNumMin) ->
%%    Now = date:unixtime(),
%%    case env:get(open_time) of
%%        OpenTime when is_number(OpenTime) andalso Now - OpenTime < ?NEW_SRV_LARGE_CONN_TIME -> 500;
%%        _ -> DbConnNumMin
%%    end.

%% ----------------------------------------------------
%% 测试代码
%% ----------------------------------------------------

c() ->
    R = emysql:execute(?DB, <<"create table role (
        id int(11) not null auto_increment,
        platform varchar(20) not null,
        zone_id int(8) not null,
        account varchar(80) not null,
        name varchar(20) not null,
        data blob not null,
        primary key (id, platform, zone_id),
        key name (name),
        key account (account)
    );">>),
    ?P("create: ~p~n", [R]).

t(Times) ->
    F1 = fun(I) ->
            S = integer_to_list(I),
            A = "account_" ++ S,
            N = "name_" ++ S,
            R = #role{id = I, platform = <<"4399">>, zone_id = 0, account = A, name = N},
            Sql = "insert into role values(?, ?, ?, ?, ?, ?)",
            emysql:execute(?DB, Sql, [I, <<"4399">>, 0, A, N, util:term_to_string(R)])
    end,
    F2 = fun(I) ->
            S = integer_to_list(I),
            A = "account_" ++ S,
            %% N = "name_" ++ S,
            %% _R = #role{id = I, platform = <<"4399">>, zone_id = 0, account = A, name = N},
            Sql = "select * from role where account = ?",
            ?MODULE:get_row(Sql, [A])
    end,
    ptester:run(Times,
        [
            {"insert", F1}
            ,{"select", F2}
        ]
    ).
