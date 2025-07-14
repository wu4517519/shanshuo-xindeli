%%----------------------------------------------------
%% @doc 合服
%%
%% @author yqhuang(QQ:19123767)
%% @end
%%----------------------------------------------------
-module(merge_util).

-export([
        dbsrc/2
        ,all_server/0
        ,batch_insert_offset/2
        ,batch_insert_offset/3
        ,batch_replace_offset/2
        ,batch_replace_offset/3
        ,delete_expire/2
        ,dao_exec_each_row/3
        ,dets_merge/5
        ,dets_merge_first/5
        ,get_merge_type/0
    ]
).

-include("common.hrl").
-include("merge.hrl").

%% 获取环境变量
get_merge_type() ->
    case application:get_env(merge_type) of
        {ok, center} -> center;
        _ -> zone
    end.

dbsrc(Platform, ZoneId) ->
    {ok, DataSource} = util:string_to_term("data_source_" ++ util:to_list(Platform) ++ util:to_list(ZoneId)),
    DataSource.

%% 获取全部源库
all_server() ->
    {ok, SrcList} = application:get_env(?merge_src_list),
    {ok, [_DbHost, _DbPort, _DbUser, _DbPass, DbName, _DbEncode, _DbConnMinNum, _DbConnMaxNum]} = application:get_env(?merge_target),
    Size = length(SrcList),
    all_server(SrcList, Size, 1, DbName).
all_server([], _, _, _) -> [];
all_server([{Platform, ZoneId, _DbHost, _DbPort, _DbUser, _DbPass, DbName, _DbEncode, _DbConnMinNum, _DbConnMaxNum, Realm} | T], Size, Index, TargetSchema) ->
    [#merge_server{platform = Platform, zone_id = ZoneId, data_source = dbsrc(Platform, ZoneId), schema = list_to_bitstring(DbName), realm = Realm, size = Size, index = Index, target_schema = TargetSchema} | all_server(T, Size, Index + 1, TargetSchema)].

batch_insert_offset(Table = #merge_table{table = TableName, server = #merge_server{schema = Schema, target_schema = TargetSchema}}, undefined) ->
    Sql = util:fbin(<<"insert into ~s.~s select * from ~s.~s">>, [TargetSchema, TableName, Schema, TableName]),
    case merge_db:exec(?merge_target, Sql, []) of
        {ok, Num} ->
            ?INFO("搬移数据表[~s][~s]数量:~w", [Schema, TableName, Num]),
            {ok, [], Table};
        {error, Reason} -> {error, Reason}
    end;

batch_insert_offset(Table = #merge_table{table = TableName, server = #merge_server{schema = Schema, target_schema = TargetSchema}}, Cloumns) ->
    Sql = util:fbin(<<"insert into ~s.~s(~s) select ~s from ~s.~s">>,[TargetSchema, TableName, Cloumns, Cloumns, Schema, TableName]),
    case merge_db:exec(?merge_target, Sql, []) of
        {ok, Num} ->
            ?INFO("搬移数据表[~s][~s]数量:~w", [Schema, TableName, Num]),
            {ok, [], Table};
        {error, Reason} -> {error, Reason}
    end.

batch_insert_offset(Table = #merge_table{table = TableName, server = #merge_server{schema = Schema, target_schema = TargetSchema}}, Cloumns, Where) ->
    Sql = util:fbin(<<"insert into ~s.~s(~s) select ~s from ~s.~s ~s">>,[TargetSchema, TableName, Cloumns, Cloumns, Schema, TableName, Where]),
    case merge_db:exec(?merge_target, Sql, []) of
        {ok, Num} ->
            ?INFO("搬移数据表[~s][~s]数量:~w", [Schema, TableName, Num]),
            {ok, [], Table};
        {error, Reason} -> {error, Reason}
    end.

batch_replace_offset(Table = #merge_table{table = TableName, server = #merge_server{schema = Schema, target_schema = TargetSchema}}, undefined) ->
    Sql = util:fbin(<<"replace into ~s.~s select * from ~s.~s">>, [TargetSchema, TableName, Schema, TableName]),
    case merge_db:exec(?merge_target, Sql, []) of
        {ok, Num} ->
            ?INFO("搬移数据表[~s][~s]数量:~w", [Schema, TableName, Num]),
            {ok, [], Table};
        {error, Reason} -> {error, Reason}
    end;

batch_replace_offset(Table = #merge_table{table = TableName, server = #merge_server{schema = Schema, target_schema = TargetSchema}}, Cloumns) ->
    Sql = util:fbin(<<"replace into ~s.~s(~s) select ~s from ~s.~s">>,[TargetSchema, TableName, Cloumns, Cloumns, Schema, TableName]),
    case merge_db:exec(?merge_target, Sql, []) of
        {ok, Num} ->
            ?INFO("搬移数据表[~s][~s]数量:~w", [Schema, TableName, Num]),
            {ok, [], Table};
        {error, Reason} -> {error, Reason}
    end.

batch_replace_offset(Table = #merge_table{table = TableName, server = #merge_server{schema = Schema, target_schema = TargetSchema}}, Cloumns, Where) ->
    Sql = util:fbin(<<"replace into ~s.~s(~s) select ~s from ~s.~s ~s">>,[TargetSchema, TableName, Cloumns, Cloumns, Schema, TableName, Where]),
    case merge_db:exec(?merge_target, Sql, []) of
        {ok, Num} ->
            ?INFO("搬移数据表[~s][~s]数量:~w", [Schema, TableName, Num]),
            {ok, [], Table};
        {error, Reason} -> {error, Reason}
    end.

%% 处理每一个数据
dao_exec_each_row(Table = #merge_table{table = TableName}, undefined, MFA) ->
    dao_exec_each_row(Table, util:fbin(<<"select * from ~s">>, [TableName]), MFA);
dao_exec_each_row(Table = #merge_table{server = #merge_server{data_source = DataSource}}, Sql, MFA) ->
    case merge_db:get_all4page(DataSource, Sql, [], 3000) of
        {ok, Data} -> do_dao_exec_each_row(Data, Table, MFA);
        {error, Reason} -> {error, Reason}
    end.
do_dao_exec_each_row([], Table, _MFA) ->
    {ok, [], Table};
do_dao_exec_each_row([Row | T], Table, MFA) ->
    case MFA of
        {Fun} -> ok = Fun(Table, Row);
        {Mod, Fun} -> ok = Mod:Fun(Table, Row)
    end,
    do_dao_exec_each_row(T, Table, MFA).

%% 删除过期数据
delete_expire(_Table = #merge_table{table = TableName, delete_expire = role}, _Cloumns) ->
    Sql = util:fbin(<<"delete from ~s where (rid, srv_id) not in (select rid, srv_id from role_ext)">>,[TableName]),
    case merge_db:exec(?merge_target, Sql, []) of
        {ok, Num} ->
            ?INFO("删除数据表[~s]数量:~w", [TableName, Num]),
            ok;
        {error, Reason} -> {error, Reason}
    end;
%% 最后才可以删除role表数据
delete_expire(role, undefined) ->
    Time = date:unixtime(zero) - 86400 * 20,
    Sql = util:fbin(<<"delete from role_ext where (rid, srv_id) in (select rid, srv_id from role where vip_lev < 1 and lev < 15 and gold_acc = 0 and login_time < ~w)">>, [Time]),
    case merge_db:exec(?merge_target, Sql, []) of
        {ok, Num} ->
            ?INFO("删除数据表[role]数量:~w", [Num]),
            ok;
        {error, Reason} -> {error, Reason}
    end;
delete_expire(#merge_table{delete_expire = Expire}, _) ->
    {error, Expire}.

%% 直接合并
dets_merge(DetsName, DetsFileName, DetsType, DetsKeyPos, ConvertFun) ->
    SrvList = merge_util:all_server(),
    %% List = [util:to_list(util:fbin(<<"~s_~w">>, [Platform, ZoneId])) || #merge_server{platform = Platform, zone_id = ZoneId} <- SrvList],
    do_dets_merge(DetsName, DetsFileName, DetsType, DetsKeyPos, ConvertFun, SrvList).

%% 直接取首服数据
dets_merge_first(DetsName, DetsFileName, DetsType, DetsKeyPos, ConvertFun) ->
    [Srv | _] = merge_util:all_server(),
    %% List = [util:to_list(util:fbin(<<"~s_~w">>, [Platform, ZoneId])) || #merge_server{platform = Platform, zone_id = ZoneId} <- SrvList],
    do_dets_merge(DetsName, DetsFileName, DetsType, DetsKeyPos, ConvertFun, [Srv]).

do_dets_merge(DetsName, DetsFileName, DetsType, DetsKeyPos, ConvertFun0, [Server = #merge_server{platform = Platform, zone_id = ZoneId} | T]) ->
    First = util:to_list(util:fbin(<<"~ts_~w">>, [Platform, ZoneId])),
    dets:open_file(DetsName, [{file, "../dets/" ++ DetsFileName}, {type, DetsType}, {keypos, DetsKeyPos}]),
    ets:new(DetsName, [DetsType, named_table, public, {keypos, DetsKeyPos}]),
    dets:delete_all_objects(DetsName),
    ets:delete_all_objects(DetsName),
    DetsStrName = util:term_to_string(DetsName),
    {ok, DetsFstName} = util:string_to_term(DetsStrName ++ "_first"),
    dets:open_file(DetsFstName, [{file, "../dets/" ++ First ++ "/" ++ DetsFileName}, {type, DetsType}, {keypos, DetsKeyPos}]),
    {InitFun, ConvertFun, EndFun} = handle_convert_fun(ConvertFun0),
    handle_fun(InitFun),
    Return = case dets:first(DetsFstName) of
        '$end_of_table' ->
            ?INFO("~s 目录下没有需要合并的数据 [~w]", [First, DetsName]),
            [];
        _ ->
            dets:traverse(DetsFstName, traverse_fun(ConvertFun, Server, DetsName))
    end,
    case Return of
        [] ->
            ?INFO("合并[~w]结果，数据量:~w", [DetsFstName, dets:info(DetsFstName, size)]),
            Back = do_dets_merge_other(T, DetsName, DetsStrName, DetsFileName, DetsType, DetsKeyPos, ConvertFun),
            handle_fun(EndFun),
            ets:delete(DetsName),
            dets:close(DetsName),
            dets:close(DetsFstName),
            Back;
        _ ->
            throw({error, util:fbin(<<"合并~w失败">>, [DetsName])})
    end.

do_dets_merge_other([], _, _, _, _, _, _) -> ok;
do_dets_merge_other([Server = #merge_server{platform = Platform, zone_id = ZoneId} | T], DetsName, DetsStrName, DetsFileName, DetsType, DetsKeyPos, ConvertFun) ->
    PlatformZone = util:to_list(util:fbin(<<"~ts_~w">>, [Platform, ZoneId])),
    {ok, DetsFlag} = util:string_to_term(DetsStrName ++ PlatformZone),
    dets:open_file(DetsFlag, [{file, "../dets/" ++ PlatformZone ++ "/" ++ DetsFileName}, {type, DetsType}, {keypos, DetsKeyPos}]),
    Return = case dets:first(DetsFlag) of
        '$end_of_table' ->
            ?INFO("~s 目录下没有需要合并的数据 [~w]", [PlatformZone, DetsName]),
            [];
        _ ->
            dets:traverse(DetsFlag, traverse_fun(ConvertFun, Server, DetsName))
    end,
    ?INFO("合并[~w]结果，数据量:~w", [DetsName, dets:info(DetsFlag, size)]),
    dets:close(DetsFlag),
    case Return of
        [] ->
            do_dets_merge_other(T, DetsName, DetsStrName, DetsFileName, DetsType, DetsKeyPos, ConvertFun);
        _ ->
             %% throw({dao_init_error, DaoMod, Msg})
             throw({error, PlatformZone, util:fbin(<<"合并~w失败">>, [DetsName])})
    end.

%% @doc 遍历函数
traverse_fun(ConvertFun, Server, DetsName) ->
    fun(Data)  ->
            case is_function(ConvertFun) of
                true ->
                    case convert_fun(ConvertFun, Data, Server, #{dets_name => DetsName}) of
                        {ok, NewData} ->
                            ets:insert(DetsName, NewData),
                            dets:insert(DetsName, NewData),
                            continue;
                        continue ->
                            continue;
                        _Err ->
                            ?ERR("合并~w时失败:~w",[DetsName, _Err]),
                            {done, false}
                    end;
                false ->
                    ets:insert(DetsName, Data),
                    dets:insert(DetsName, Data),
                    continue
            end
    end.

%% @doc 处理流程回调函数
handle_convert_fun(undefined) ->
    {undefined, undefined, undefined};
handle_convert_fun(Convert) when is_function(Convert) ->
    {undefined, Convert, undefined};
handle_convert_fun({InitFun, ConvertFun, EndFun}) ->
    {InitFun, ConvertFun, EndFun}.

%% @doc 数据转换函数
convert_fun(Fun, Data, MergeServer, Opts) ->
    case erlang:is_function(Fun, 1) of
        true ->
            %% 处理之前的 case ConvertFun(Data) of 的情况
            handle_fun({Fun, [Data]});
        false ->
            handle_fun({Fun, [Data, MergeServer, Opts]})
    end.

%% @doc 函数调用
handle_fun(undefined) -> handle_fun_rtn(skip, undefined);
handle_fun(Fun) when is_function(Fun) ->
    handle_fun_rtn(catch Fun(), Fun);
handle_fun(Fun = {F, A}) when is_function(F) andalso is_list(A) ->
    case catch erlang:is_function(F, length(A)) of
        true ->
            handle_fun_rtn(catch erlang:apply(F, A), Fun);
        Err ->
            ?ERR("未知的函数调用:~w, Err:~w", [Fun, Err]),
            {false, "未知的函数调用"}
    end;
handle_fun(Fun = {Mod, F, A}) when is_list(A) ->
    case catch erlang:function_exported(Mod, F, length(A)) of
        true ->
            handle_fun_rtn(catch erlang:apply(Mod, F, A), Fun);
        Err ->
            ?ERR("未知的函数调用:~w, Err:~w", [Fun, Err]),
            {false, "未知的函数调用"}
    end;
handle_fun(Unknow) ->
    ?ERR("未知的函数调用:~w", [Unknow]),
    {false, "未知的函数调用"}.

handle_fun_rtn(skip, _Fun) ->
    continue;
handle_fun_rtn(continue, _Fun) ->
    continue;
handle_fun_rtn({ok, Rtn}, _Fun) ->
    {ok, Rtn};
handle_fun_rtn(Unknow, Fun) ->
    ?ERR("执行~w时得到错误的返回:~w", [Fun, Unknow]),
    {false, "错误的返回"}.
