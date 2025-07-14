%%----------------------------------------------------
%% 数据库访问接口封装
%%
%% 使用的数据库驱动是mysql，这里的对一些常用的数据库
%% 操作进行重新封装，忽略了一些不常使用到的返回信息
%% 以方便使用，如果你需要这些返回信息，可以直接使用mysql
%% 的接口，目前这里提供的接口都不支持同时处理多条查询或更新，比如:
%% "select * from role where name = 'yeahoo'; update role set login = 1"
%%
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(merge_db).
-export(
    [
        init/0
        ,exec/2
        ,exec/3
        ,select_limit/4
        ,select_limit/5
        ,get_one/2
        ,get_one/3
        ,get_row/2
        ,get_row/3
        ,get_all/2
        ,get_all/3
        ,get_all4page/4
        ,format_sql/2
        ,insert_vals_sql/1
        ,get_columns/2
        ,print_sql/1
    ]
).
-include("common.hrl").
-include("merge.hrl").
-include("emysql.hrl").

-define(NEW_SRV_LARGE_CONN_TIME, 86400).  %% 开新服后维持大连接的时间（单位：秒）
-define(mysql_merge_timeout, 86400000). %% 超时时间

%% @doc 初始化数据库
init() ->
    {ok, [DbHost, DbPort, DbUser, DbPass, DbName, DbEncode, DbConnNumMin, DbConnNumMax]} = application:get_env(?merge_target),
    emysql:add_pool(merge_target, DbConnNumMin, DbConnNumMax, DbUser, DbPass, DbHost, DbPort, DbName, DbEncode),
    {ok, SrvList} = application:get_env(?merge_src_list),
    ?DEBUG("加载merge_target数据库连接"),
    lists:foreach(
        fun({Platform, ZoneId, DbHost1, DbPort1, 
                    DbUser1, DbPass1, DbName1,
                    DbEncode1, DbConnNumMin1, DbConnNumMax1, _
                }) ->
                DataSource = merge_util:dbsrc(Platform, ZoneId),
                ?DEBUG("加载~w数据库连接",[DataSource]),
                emysql:add_pool(DataSource, DbConnNumMin1, DbConnNumMax1, DbUser1, DbPass1, DbHost1, DbPort1, DbName1, DbEncode1)
        end, SrvList),
    ok.

%% @doc 执行一条数据库语句，注意：不能用这个接口执行查询类的语句
exec(DataSource, Sql) ->
    exec(DataSource, Sql, []).

%% @doc 执行一条数据库语句，带参数，注意：不能用这个接口执行查询类的语句
exec(DataSource, Sql, Args) ->
    Query = format_sql(Sql, Args),
    print_sql(Query),
    case catch emysql:execute(DataSource, Sql, Args, ?mysql_merge_timeout) of
	#ok_packet{affected_rows = Rows} -> {ok, Rows};
        #error_packet{msg = Msg} -> {error, Msg};
        Err -> {error, Err}
    end.

%% @doc 执行分页查询，返回结果中的所有行
select_limit(DataSource, Sql, Offset, Num) ->
    select_limit(DataSource, Sql, [], Offset, Num).

%% @doc 执行分页查询(带格式化参数)，返回结果中的所有行
select_limit(DataSource, Sql, Args, Offset, Num) ->
    S = list_to_binary([Sql, " limit ", integer_to_list(Offset), ", ", integer_to_list(Num)]),
    Query = format_sql(S, Args),
    print_sql(Query),
    case catch emysql:execute(DataSource, S, Args, ?mysql_merge_timeout) of
        #result_packet{rows = Rows} -> {ok, Rows};
        #error_packet{msg = Msg} -> {error, Msg};
        Err -> {error, Err}
    end.

%% @doc 取出查询结果中的第一行第一列(不带格式化参数)
%% <div>注意：必须确保返回结果中不会多于一行一列，其它情况或未找到时返回{error, undefined}</div>
get_one(DataSource, Sql) ->
    get_one(DataSource, Sql, []).

%% @doc 取出查询结果中的第一行第一列(带有格式化参数)
%% <div>注意：必须确保返回结果中不会多于一行一列，其它情况或未找到时返回{error, undefined}</div>
get_one(DataSource, Sql, Args) ->
    Query = format_sql(Sql, Args),
    print_sql(Query),
    case catch emysql:execute(DataSource, Sql, Args, ?mysql_merge_timeout) of
        #result_packet{rows = []} -> {ok, undefined};
        #result_packet{rows = [[R]]} -> {ok, R};
        #error_packet{msg = Msg} -> {error, Msg};
        Err -> {error, Err}
    end.

%% @doc 取出查询结果中的第一行
%% <div>注意：必须确保返回结果中不会多于一行，其它情况或未找到时返回{ok, undefined}</div>
get_row(DataSource, Sql) ->
    get_row(DataSource, Sql, []).

%% @doc 取出查询结果中的第一行(带有格式化参数)
%% <div>注意：必须确保返回结果中不会多于一行，其它情况或未找到时返回{ok, undefined}</div>
get_row(DataSource, Sql, Args) ->
    Query = format_sql(Sql, Args),
    print_sql(Query),
    case catch emysql:execute(DataSource, Sql, Args, ?mysql_merge_timeout) of
        #result_packet{rows = [R]} -> {ok, R};
        #result_packet{rows = []} -> {ok, undefined};
        #error_packet{msg = Msg} -> {error, Msg};
        Err -> {error, Err}
    end.

%% @doc 取出查询结果中的所有行
get_all(DataSource, Sql) ->
    get_all(DataSource, Sql, []).

%% @doc 取出查询结果中的所有行
get_all(DataSource, Sql, Args) ->
    Query = format_sql(Sql, Args),
    print_sql(Query),
    case catch emysql:execute(DataSource, Sql, Args, ?mysql_merge_timeout) of
        #result_packet{rows = R} -> {ok, R};
        #error_packet{msg = Msg} -> {error, Msg};
        Err -> {error, Err}
    end.

%% @doc 获取指定表所有列
get_columns(DataSource, TableName) ->
    Sql = lists:concat(["select * from ", binary_to_list(TableName), " where 1=2"]),
    case catch emysql:execute(DataSource, Sql, [], ?mysql_merge_timeout) of
        #result_packet{field_list = L} -> {ok, [binary_to_list(Name) || #field{name = Name} <- L]};
        #error_packet{msg = Msg} -> {error, Msg};
        Err -> {error, Err}
    end.

%% @doc 创建插入语句值部分
-spec insert_vals_sql(Fields::list()) -> string().
insert_vals_sql(Fields) ->
    Sql = lists:concat(["(", string:join(lists:duplicate(length(Fields), "~s"), ","), ")"]),
    binary_to_list(format_sql(Sql, Fields)).

%% @doc 翻页读取数据
get_all4page(DataSource, Sql, Args, PageSize) ->
    NewSql =  list_to_binary([Sql, <<" limit ?, ?">>]),
    get_all4page(DataSource, NewSql, Args, 0, PageSize, []).

get_all4page(DataSource, NewSql, Args, PageIndex, PageSize, AllData) ->
    case get_all(DataSource, NewSql, Args ++ [PageIndex * PageSize, PageSize]) of
        {ok, []} -> {ok, AllData};
        {ok, Rs} ->
            get_all4page(DataSource, NewSql, Args, PageIndex + 1, PageSize, Rs ++ AllData);
        {error, Reason} ->
            {error, Reason}
    end.

%% @spec format_sql(Sql, Args) -> iolist()
%% Sql = string() | iolist()
%% Args = list()
%% @doc 格式化sql语
format_sql(Sql, Args) when is_list(Sql) ->
    S = re:replace(Sql, "\\?", "~s", [global, {return, list}]),
    L = [ emysql_util:encode(A) || A <- Args],
    list_to_bitstring(io_lib:format(S, L));
format_sql(Sql, Args) when is_bitstring(Sql) ->
    format_sql(bitstring_to_list(Sql), Args).

%% SQL输出
print_sql(_Sql) ->
    %% ?INFO("sql==>~s", [_Sql]),
    ok.

%% ----------------------------------------------------
%% 内部方法
%% ----------------------------------------------------
